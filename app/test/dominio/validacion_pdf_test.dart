import 'dart:typed_data';

import 'package:correspondencia/dominio/validacion_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List conCabecera(int tamano) =>
    Uint8List(tamano)..setAll(0, '%PDF-'.codeUnits);

void main() {
  final pdf = Uint8List.fromList([...'%PDF-1.7\n'.codeUnits, ...List.filled(100, 32)]);

  test('acepta un PDF aunque la extensión esté en mayúsculas', () {
    expect(validarPdf('solicitud.PDF', pdf), isNull);
  });
  test('rechaza otra extensión', () {
    expect(validarPdf('foto.jpg', pdf), 'El archivo debe ser PDF.');
  });
  test('rechaza contenido que no es PDF', () {
    expect(validarPdf('falso.pdf', Uint8List.fromList('hola'.codeUnits)),
        'El archivo no es un PDF válido.');
    expect(validarPdf('vacio.pdf', Uint8List(0)), 'El archivo no es un PDF válido.');
  });
  test('límite de 10 MB', () {
    expect(validarPdf('grande.pdf', conCabecera(10485761)), 'El PDF supera 10 MB.');
    expect(validarPdf('justo.pdf', conCabecera(10485760)), isNull);
  });
}
