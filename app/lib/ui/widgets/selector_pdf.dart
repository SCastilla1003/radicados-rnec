import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../dominio/validacion_pdf.dart';
import '../formato.dart';
import 'visor_pdf.dart';

typedef ArchivoElegido = ({String nombre, Uint8List bytes});

/// Abre el diálogo de Windows para elegir un PDF.
Future<ArchivoElegido?> elegirPdfDelDisco() async {
  final archivo = await openFile(acceptedTypeGroups: const [
    XTypeGroup(label: 'PDF', extensions: ['pdf']),
  ]);
  if (archivo == null) return null;
  return (nombre: archivo.name, bytes: await archivo.readAsBytes());
}

/// Campo para adjuntar un PDF: valida tipo y tamaño y permite verlo.
class SelectorPdf extends StatefulWidget {
  final String etiqueta;
  final void Function(String nombre, Uint8List bytes) alElegir;

  /// Error a mostrar desde afuera (por ejemplo, "adjunte el PDF").
  final String? error;

  /// Para pruebas: reemplaza el diálogo de Windows.
  final Future<ArchivoElegido?> Function() elegir;

  const SelectorPdf({
    super.key,
    required this.etiqueta,
    required this.alElegir,
    this.error,
    this.elegir = elegirPdfDelDisco,
  });

  @override
  State<SelectorPdf> createState() => _SelectorPdfState();
}

class _SelectorPdfState extends State<SelectorPdf> {
  ArchivoElegido? _archivo;
  String? _errorPropio;

  Future<void> _elegir() async {
    final a = await widget.elegir();
    if (a == null || !mounted) return;
    final error = validarPdf(a.nombre, a.bytes);
    setState(() {
      _errorPropio = error;
      if (error == null) _archivo = a;
    });
    if (error == null) widget.alElegir(a.nombre, a.bytes);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final error = _errorPropio ?? (_archivo == null ? widget.error : null);
    final a = _archivo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.etiqueta, style: tema.textTheme.labelLarge),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(
                color: error != null
                    ? tema.colorScheme.error
                    : tema.colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(a == null ? Icons.upload_file : Icons.picture_as_pdf,
                  color: a == null ? Colors.black45 : const Color(0xFFC62828)),
              const SizedBox(width: 12),
              Expanded(
                child: a == null
                    ? const Text('Ningún archivo elegido (solo PDF, máximo 10 MB)')
                    : Text('${a.nombre} · ${fmtTamano(a.bytes.length)}',
                        overflow: TextOverflow.ellipsis),
              ),
              if (a != null)
                TextButton(
                  onPressed: () => mostrarPdf(context, a.bytes, a.nombre),
                  child: const Text('Ver'),
                ),
              OutlinedButton(
                onPressed: _elegir,
                child: Text(a == null ? 'Elegir PDF' : 'Cambiar'),
              ),
            ],
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error,
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.error)),
        ],
      ],
    );
  }
}
