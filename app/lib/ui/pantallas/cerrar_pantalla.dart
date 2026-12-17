import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../../repositorios/solicitudes_repo.dart';
import '../arranque.dart';
import '../sesion.dart';
import '../widgets/selector_pdf.dart';

/// Responde y cierra un caso. Devuelve `true` al cerrar.
class CerrarPantalla extends StatefulWidget {
  final int solicitudId;
  final Future<ArchivoElegido?> Function() elegirPdf;

  const CerrarPantalla(this.solicitudId,
      {super.key, this.elegirPdf = elegirPdfDelDisco});

  @override
  State<CerrarPantalla> createState() => _CerrarPantallaState();
}

class _CerrarPantallaState extends State<CerrarPantalla> {
  Solicitud? _solicitud;
  ArchivoElegido? _respuesta;
  ArchivoElegido? _recibido;
  String? _errorRespuesta;
  String? _errorRecibido;
  String? _error;
  bool _cerrando = false;

  @override
  void initState() {
    super.initState();
    SolicitudesRepo(context.read<Servicios>().bd)
        .obtener(widget.solicitudId)
        .then((s) {
      if (mounted) setState(() => _solicitud = s);
    }, onError: (Object _) {
      if (mounted) setState(() => _error = 'No se pudo cargar el caso.');
    });
  }

  Future<void> _cerrar() async {
    setState(() {
      _errorRespuesta =
          _respuesta == null ? 'Adjunte el PDF de la respuesta.' : null;
      _errorRecibido =
          _recibido == null ? 'Adjunte el PDF del recibido firmado.' : null;
    });
    final s = _solicitud;
    if (_respuesta == null || _recibido == null || s == null) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar el caso'),
        content: Text('Al cerrar, el caso no se podrá modificar. '
            '¿Cerrar el caso ${s.radicadoEntrada}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cerrar caso')),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    setState(() {
      _cerrando = true;
      _error = null;
    });
    final servicios = context.read<Servicios>();
    final usuario = context.read<Sesion>().usuario!;
    try {
      final salida = await servicios.cierre.cerrarEntregaFisica(
        solicitudId: s.id,
        nombrePdfRespuesta: _respuesta!.nombre,
        bytesRespuesta: _respuesta!.bytes,
        nombrePdfRecibido: _recibido!.nombre,
        bytesRecibido: _recibido!.bytes,
        quien: usuario,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Caso cerrado con radicado de salida $salida')));
      Navigator.pop(context, true);
    } on ErrorValidacion catch (e) {
      setState(() => _error = e.mensaje);
    } catch (_) {
      setState(() => _error =
          'No se pudo cerrar el caso. Intente de nuevo; si continúa, avise al administrador.');
    } finally {
      if (mounted) setState(() => _cerrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final s = _solicitud;
    return Scaffold(
      appBar: AppBar(
          title: Text(s == null ? 'Responder y cerrar' : 'Responder y cerrar ${s.radicadoEntrada}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Al cerrar se genera el radicado de salida vinculado a '
                        'este caso.',
                        style: tema.textTheme.bodySmall),
                    const SizedBox(height: 20),
                    SelectorPdf(
                      etiqueta: 'PDF de la respuesta *',
                      error: _errorRespuesta,
                      elegir: widget.elegirPdf,
                      alElegir: (n, b) => setState(() {
                        _respuesta = (nombre: n, bytes: Uint8List.fromList(b));
                        _errorRespuesta = null;
                      }),
                    ),
                    const SizedBox(height: 24),
                    Text('Forma de entrega', style: tema.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    RadioGroup<MedioEntrega>(
                      groupValue: MedioEntrega.fisico,
                      onChanged: (_) {},
                      child: const Column(
                        children: [
                          RadioListTile<MedioEntrega>(
                            value: MedioEntrega.fisico,
                            title: Text('Entregado en físico'),
                            contentPadding: EdgeInsets.zero,
                          ),
                          RadioListTile<MedioEntrega>(
                            value: MedioEntrega.correo,
                            enabled: false,
                            title: Text('Correo'),
                            subtitle: Text('Disponible próximamente'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SelectorPdf(
                      etiqueta: 'PDF del recibido firmado *',
                      error: _errorRecibido,
                      elegir: widget.elegirPdf,
                      alElegir: (n, b) => setState(() {
                        _recibido = (nombre: n, bytes: Uint8List.fromList(b));
                        _errorRecibido = null;
                      }),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: TextStyle(color: tema.colorScheme.error)),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: _cerrando ? null : () => Navigator.pop(context, false),
                          child: const Text('Cancelar'),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: (_cerrando || s == null) ? null : _cerrar,
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('Cerrar caso'),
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
    );
  }
}
