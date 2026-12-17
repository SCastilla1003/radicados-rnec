import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../../dominio/semaforo.dart';
import '../../repositorios/calendario_repo.dart';
import '../../repositorios/solicitudes_repo.dart';
import '../arranque.dart';
import '../formato.dart';
import '../sesion.dart';
import '../widgets/linea_tiempo.dart';
import '../widgets/selector_pdf.dart';
import '../widgets/semaforo_etiqueta.dart';
import '../widgets/visor_pdf.dart';
import 'cerrar_pantalla.dart';

class _DatosDetalle {
  final Solicitud solicitud;
  final List<Seguimiento> seguimientos;
  final List<DocumentoInfo> documentos;
  final ColorSemaforo semaforo;
  const _DatosDetalle(
      this.solicitud, this.seguimientos, this.documentos, this.semaforo);
}

class DetallePantalla extends StatefulWidget {
  final int solicitudId;

  /// Para pruebas: reemplaza el diálogo de Windows de la pantalla de cierre.
  final Future<ArchivoElegido?> Function() elegirPdf;

  const DetallePantalla(this.solicitudId,
      {super.key, this.elegirPdf = elegirPdfDelDisco});

  @override
  State<DetallePantalla> createState() => _DetallePantallaState();
}

class _DetallePantallaState extends State<DetallePantalla> {
  _DatosDetalle? _datos;
  Object? _error;
  final _nota = TextEditingController();
  bool _guardandoNota = false;
  String? _errorNota;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _nota.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final bd = context.read<Servicios>().bd;
    final repo = SolicitudesRepo(bd);
    try {
      final s = await repo.obtener(widget.solicitudId);
      final seg = await repo.seguimientos(widget.solicitudId);
      final docs = await repo.documentos(widget.solicitudId);
      final calendario = await cargarCalendario(bd);
      final semaforo = calcularSemaforo(
        hoy: DateTime.now(),
        fechaLimite: s.fechaLimite,
        cerrado: s.estado == EstadoSolicitud.cerrado,
        calendario: calendario,
      );
      if (mounted) {
        setState(() {
          _datos = _DatosDetalle(s, seg, docs, semaforo);
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _agregarNota() async {
    setState(() {
      _guardandoNota = true;
      _errorNota = null;
    });
    final servicios = context.read<Servicios>();
    final usuario = context.read<Sesion>().usuario!;
    try {
      await servicios.bandeja.agregarNota(widget.solicitudId, _nota.text, usuario);
      _nota.clear();
      await _cargar();
    } on ErrorValidacion catch (e) {
      setState(() => _errorNota = e.mensaje);
    } catch (_) {
      setState(() => _errorNota = 'No se pudo guardar la nota. Intente de nuevo.');
    } finally {
      if (mounted) setState(() => _guardandoNota = false);
    }
  }

  Future<void> _verDocumento(DocumentoInfo d) async {
    final bytes = await SolicitudesRepo(context.read<Servicios>().bd)
        .contenidoDocumento(d.id);
    if (mounted) await mostrarPdf(context, bytes, d.nombreArchivo);
  }

  Future<void> _guardarCopia(DocumentoInfo d) async {
    final mensajero = ScaffoldMessenger.of(context);
    final repo = SolicitudesRepo(context.read<Servicios>().bd);
    final destino = await getSaveLocation(
      suggestedName: d.nombreArchivo,
      acceptedTypeGroups: const [XTypeGroup(label: 'PDF', extensions: ['pdf'])],
    );
    if (destino == null) return;
    try {
      final bytes = await repo.contenidoDocumento(d.id);
      await File(destino.path).writeAsBytes(bytes, flush: true);
      mensajero.showSnackBar(const SnackBar(content: Text('Copia guardada.')));
    } catch (_) {
      mensajero.showSnackBar(const SnackBar(
          content: Text('No se pudo guardar la copia. Elija otra carpeta.')));
    }
  }

  Future<void> _responderYCerrar(Solicitud s) async {
    final cerrado = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => CerrarPantalla(s.id, elegirPdf: widget.elegirPdf)));
    if (cerrado == true) await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final d = _datos;
    if (_error != null && d == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Caso')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('No se pudo cargar el caso.'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _cargar, child: const Text('Reintentar')),
          ]),
        ),
      );
    }
    if (d == null) {
      return Scaffold(
          appBar: AppBar(title: const Text('Caso')),
          body: const Center(child: CircularProgressIndicator()));
    }
    final s = d.solicitud;
    final abierto = s.estado == EstadoSolicitud.enTramite;
    return Scaffold(
      appBar: AppBar(title: Text('Caso ${s.radicadoEntrada}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _encabezado(s, d.semaforo, abierto),
                  const SizedBox(height: 16),
                  _datosCaso(s),
                  const SizedBox(height: 16),
                  _documentos(d.documentos),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(flex: 4, child: _bitacora(d.seguimientos, abierto)),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(String titulo, Widget hijo) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titulo, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              hijo,
            ],
          ),
        ),
      );

  Widget _encabezado(Solicitud s, ColorSemaforo semaforo, bool abierto) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.radicadoEntrada,
                          style: tema.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 16, children: [
                        SemaforoEtiqueta(semaforo),
                        Text(s.estado.etiqueta),
                        if (s.radicadoSalida != null)
                          Text('Salida: ${s.radicadoSalida}',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                    ],
                  ),
                ),
                if (abierto)
                  FilledButton.icon(
                    onPressed: () => _responderYCerrar(s),
                    icon: const Icon(Icons.reply),
                    label: const Text('Responder y cerrar'),
                  ),
              ],
            ),
            if (!abierto && s.fechaCierre != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(children: [
                  const Icon(Icons.lock_outline, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Caso cerrado el ${fmtFechaHora(s.fechaCierre!)} '
                        '— no admite cambios.'),
                  ),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _datosCaso(Solicitud s) {
    final filas = <(String, String?)>[
      ('Remitente', s.remitenteNombre),
      ('Correo', s.remitenteCorreo),
      ('Teléfono', s.remitenteTelefono),
      ('Tipo de solicitud', s.tipoNombre),
      ('Medio de ingreso', s.medioIngreso.etiqueta),
      ('Asunto', s.asunto),
      ('Fecha de ingreso', fmtFechaHora(s.fechaIngreso)),
      ('Plazo', '${s.plazoDiasHabiles} días hábiles'),
      ('Fecha límite', fmtFecha(s.fechaLimite)),
      ('Folios', s.folios?.toString()),
      ('Anexos', s.anexos),
      if (s.medioEntrega != null) ('Entrega', s.medioEntrega!.etiqueta),
    ];
    final etiqueta = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Colors.black54);
    return _tarjeta(
      'Datos del caso',
      Column(
        children: [
          for (final (nombre, valor) in filas)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 150, child: Text(nombre, style: etiqueta)),
                  Expanded(child: SelectableText(valor ?? '—')),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _documentos(List<DocumentoInfo> docs) => _tarjeta(
        'Documentos',
        Column(
          children: [
            for (final d in docs)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.picture_as_pdf, color: Color(0xFFC62828)),
                title: Text(d.clase.etiqueta),
                subtitle: Text('${d.nombreArchivo} · ${fmtTamano(d.tamanoBytes)} · '
                    '${fmtFechaHora(d.subidoEn)}'),
                trailing: Wrap(spacing: 4, children: [
                  TextButton(
                      onPressed: () => _verDocumento(d), child: const Text('Ver')),
                  TextButton(
                      onPressed: () => _guardarCopia(d),
                      child: const Text('Guardar copia')),
                ]),
              ),
          ],
        ),
      );

  Widget _bitacora(List<Seguimiento> seg, bool abierto) => _tarjeta(
        'Bitácora',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LineaTiempo(seg),
            if (abierto) ...[
              const Divider(),
              const SizedBox(height: 8),
              TextField(
                controller: _nota,
                minLines: 2,
                maxLines: 5,
                maxLength: 2000,
                decoration: InputDecoration(
                    labelText: 'Agregar nota', errorText: _errorNota),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: _guardandoNota ? null : _agregarNota,
                  child: const Text('Guardar nota'),
                ),
              ),
            ],
          ],
        ),
      );
}
