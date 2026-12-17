import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../dominio/dias_habiles.dart';
import '../../dominio/modelos.dart';
import '../../repositorios/calendario_repo.dart';
import '../../repositorios/tipos_repo.dart';
import '../../servicios/radicacion_servicio.dart';
import '../arranque.dart';
import '../formato.dart';
import '../sesion.dart';
import '../widgets/selector_pdf.dart';
import 'detalle_pantalla.dart';

class RadicarPantalla extends StatefulWidget {
  /// Para pruebas: reemplaza el diálogo de Windows para elegir el PDF.
  final Future<ArchivoElegido?> Function() elegirPdf;

  const RadicarPantalla({super.key, this.elegirPdf = elegirPdfDelDisco});

  @override
  State<RadicarPantalla> createState() => _RadicarPantallaState();
}

class _RadicarPantallaState extends State<RadicarPantalla> {
  final _form = GlobalKey<FormState>();
  final _campoPlazo = GlobalKey<FormFieldState<String>>();
  final _campoTipo = GlobalKey<FormFieldState<int>>();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _telefono = TextEditingController();
  final _asunto = TextEditingController();
  final _plazo = TextEditingController();
  final _folios = TextEditingController();
  final _anexos = TextEditingController();
  MedioIngreso _medio = MedioIngreso.fisico;
  int? _tipoId;
  List<TipoSolicitud> _tipos = const [];
  CalendarioHabil? _calendario;
  String? _nombrePdf;
  Uint8List? _bytesPdf;
  String? _errorPdf;
  String? _error;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final bd = context.read<Servicios>().bd;
    try {
      final tipos = await tiposActivos(bd);
      final calendario = await cargarCalendario(bd);
      if (!mounted) return;
      setState(() {
        _tipos = tipos;
        _calendario = calendario;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudieron cargar los tipos de solicitud. Cierre y vuelva a abrir esta pantalla.');
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_nombre, _correo, _telefono, _asunto, _plazo, _folios, _anexos]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _plazoNumero => int.tryParse(_plazo.text.trim());

  DatosRadicacion _datos() => DatosRadicacion(
        remitenteNombre: _nombre.text,
        remitenteCorreo: _correo.text,
        remitenteTelefono: _telefono.text,
        medioIngreso: _medio,
        tipoSolicitudId: _tipoId ?? 0,
        asunto: _asunto.text,
        plazoDiasHabiles: _plazoNumero ?? 0,
        folios: int.tryParse(_folios.text.trim()),
        anexos: _anexos.text,
        nombreArchivoPdf: _nombrePdf ?? '',
        bytesPdf: _bytesPdf ?? Uint8List(0),
      );

  Future<void> _radicar() async {
    final formOk = _form.currentState!.validate();
    setState(() => _errorPdf =
        _bytesPdf == null ? 'Adjunte el PDF de la solicitud.' : null);
    if (!formOk || _bytesPdf == null || _guardando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final servicios = context.read<Servicios>();
    final usuario = context.read<Sesion>().usuario!;
    try {
      final s = await servicios.radicacion.radicar(_datos(), usuario);
      if (!mounted) return;
      await _mostrarRadicado(s);
    } on ErrorValidacion catch (e) {
      setState(() => _error = e.mensaje);
    } catch (_) {
      setState(() => _error =
          'No se pudo radicar. Intente de nuevo; si continúa, avise al administrador.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _mostrarRadicado(Solicitud s) async {
    final verCaso = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 40),
        title: Text('Radicado ${s.radicadoEntrada}'),
        content: Text('Fecha y hora: ${fmtFechaHora(s.fechaIngreso)}\n'
            'Fecha límite de respuesta: ${fmtFecha(s.fechaLimite)}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Volver a la bandeja')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ver caso')),
        ],
      ),
    );
    if (!mounted) return;
    if (verCaso == true) {
      await Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => DetallePantalla(s.id)));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final plazo = _plazoNumero;
    final fechaLimite = (_calendario != null && plazo != null && plazo >= 1 && plazo <= 90)
        ? _calendario!.sumarDiasHabiles(DateTime.now(), plazo)
        : null;

    Widget seccion(String titulo, List<Widget> hijos) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: tema.textTheme.titleMedium),
            const SizedBox(height: 12),
            ...hijos,
            const SizedBox(height: 24),
          ],
        );
    Widget fila(List<Widget> hijos) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < hijos.length; i++) ...[
              if (i > 0) const SizedBox(width: 16),
              Expanded(child: hijos[i]),
            ],
          ],
        );
    String? obligatorio(String? v, String msg) =>
        (v == null || v.trim().isEmpty) ? msg : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Nueva radicación')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  autovalidateMode: AutovalidateMode.onUnfocus,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('El número de radicado y la fecha y hora se asignan '
                          'al guardar.',
                          style: tema.textTheme.bodySmall),
                      const SizedBox(height: 20),
                      seccion('Remitente', [
                        TextFormField(
                          controller: _nombre,
                          autofocus: true,
                          maxLength: largoRemitente,
                          decoration: const InputDecoration(
                              labelText: 'Nombre del remitente *',
                              counterText: ''),
                          validator: (v) =>
                              obligatorio(v, 'Escriba el nombre del remitente.'),
                        ),
                        const SizedBox(height: 12),
                        fila([
                          TextFormField(
                            controller: _correo,
                            maxLength: largoCorreo,
                            decoration: const InputDecoration(
                                labelText: 'Correo',
                                counterText: '',
                                helperText: 'Para enviarle el acuse y la respuesta'),
                            validator: validarCorreoOpcional,
                          ),
                          TextFormField(
                            controller: _telefono,
                            maxLength: largoTelefono,
                            decoration: const InputDecoration(
                                labelText: 'Teléfono', counterText: ''),
                          ),
                        ]),
                      ]),
                      seccion('Solicitud', [
                        fila([
                          DropdownButtonFormField<MedioIngreso>(
                            isExpanded: true,
                            initialValue: _medio,
                            decoration: const InputDecoration(
                                labelText: 'Medio de ingreso *'),
                            items: [
                              for (final m in MedioIngreso.values)
                                DropdownMenuItem(value: m, child: Text(m.etiqueta)),
                            ],
                            onChanged: (v) => setState(() => _medio = v!),
                          ),
                          DropdownButtonFormField<int>(
                            key: _campoTipo,
                            isExpanded: true,
                            initialValue: _tipoId,
                            decoration: const InputDecoration(
                                labelText: 'Tipo de solicitud *'),
                            items: [
                              for (final t in _tipos)
                                DropdownMenuItem(value: t.id, child: Text(t.nombre)),
                            ],
                            validator: (v) =>
                                v == null ? 'Elija el tipo de solicitud.' : null,
                            onChanged: (v) => setState(() {
                              _tipoId = v;
                              final tipo = _tipos.firstWhere((t) => t.id == v);
                              _plazo.text = '${tipo.plazoDiasHabiles}';
                              final campo = _campoPlazo.currentState;
                              campo?.didChange(_plazo.text);
                              if (campo?.hasError ?? false) campo!.validate();
                              final campoTipo = _campoTipo.currentState;
                              if (campoTipo?.hasError ?? false) {
                                WidgetsBinding.instance.addPostFrameCallback(
                                    (_) => campoTipo!.validate());
                              }
                            }),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _asunto,
                          maxLines: 2,
                          maxLength: largoAsunto,
                          decoration: const InputDecoration(labelText: 'Asunto *'),
                          validator: (v) => obligatorio(v, 'Escriba el asunto.'),
                        ),
                        const SizedBox(height: 4),
                        fila([
                          TextFormField(
                            key: _campoPlazo,
                            controller: _plazo,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Plazo (días hábiles) *',
                              helperText: fechaLimite == null
                                  ? ' '
                                  : 'Fecha límite: ${fmtFecha(fechaLimite)}',
                            ),
                            onChanged: (_) => setState(() {
                              final campo = _campoPlazo.currentState;
                              if (campo?.hasError ?? false) campo!.validate();
                            }),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              return (n == null || n < 1 || n > 90)
                                  ? 'El plazo debe estar entre 1 y 90 días hábiles.'
                                  : null;
                            },
                          ),
                          TextFormField(
                            controller: _folios,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Folios', helperText: 'Número de hojas'),
                            validator: (v) {
                              final t = v?.trim() ?? '';
                              if (t.isEmpty) return null;
                              final n = int.tryParse(t);
                              return (n == null || n < 1)
                                  ? 'Los folios deben ser 1 o más.'
                                  : null;
                            },
                          ),
                          TextFormField(
                            controller: _anexos,
                            maxLength: largoAnexos,
                            decoration: const InputDecoration(
                                labelText: 'Anexos',
                                helperText: 'Descripción breve',
                                counterText: ''),
                          ),
                        ]),
                      ]),
                      seccion('Documento', [
                        SelectorPdf(
                          etiqueta: 'PDF de la solicitud *',
                          error: _errorPdf,
                          elegir: widget.elegirPdf,
                          alElegir: (nombre, bytes) => setState(() {
                            _nombrePdf = nombre;
                            _bytesPdf = bytes;
                            _errorPdf = null;
                          }),
                        ),
                      ]),
                      if (_error != null) ...[
                        Text(_error!,
                            style: TextStyle(color: tema.colorScheme.error)),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: _guardando ? null : () => Navigator.pop(context),
                            child: const Text('Cancelar'),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            onPressed: _guardando ? null : _radicar,
                            icon: _guardando
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.save_outlined),
                            label: const Text('Radicar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
