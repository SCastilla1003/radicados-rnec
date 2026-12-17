import 'dart:typed_data';

const tamanoMaximoPdf = 10 * 1024 * 1024;

/// Devuelve `null` si el archivo es un PDF aceptable, o el mensaje de error.
String? validarPdf(String nombreArchivo, Uint8List bytes) {
  if (!nombreArchivo.toLowerCase().endsWith('.pdf')) {
    return 'El archivo debe ser PDF.';
  }
  const cabecera = [0x25, 0x50, 0x44, 0x46, 0x2D]; // %PDF-
  if (bytes.length < cabecera.length) return 'El archivo no es un PDF válido.';
  for (var i = 0; i < cabecera.length; i++) {
    if (bytes[i] != cabecera[i]) return 'El archivo no es un PDF válido.';
  }
  if (bytes.length > tamanoMaximoPdf) return 'El PDF supera 10 MB.';
  return null;
}
