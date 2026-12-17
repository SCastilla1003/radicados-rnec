import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// Muestra un PDF que ya está en memoria.
class VisorPdf extends StatelessWidget {
  final Uint8List bytes;
  final String nombre;
  const VisorPdf({super.key, required this.bytes, required this.nombre});

  @override
  Widget build(BuildContext context) =>
      PdfViewer.data(bytes, sourceName: nombre);
}

/// Abre el PDF en un diálogo grande.
Future<void> mostrarPdf(BuildContext context, Uint8List bytes, String nombre) =>
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(32),
        child: Column(
          children: [
            ListTile(
              title: Text(nombre),
              trailing: IconButton(
                tooltip: 'Cerrar',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const Divider(height: 1),
            Expanded(child: VisorPdf(bytes: bytes, nombre: nombre)),
          ],
        ),
      ),
    );
