import 'package:correspondencia/ui/formato.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_CO'));

  test('fecha dd/MM/yyyy', () {
    expect(fmtFecha(DateTime(2027, 1, 12)), '12/01/2027');
  });
  test('fecha y hora', () {
    final t = fmtFechaHora(DateTime(2026, 12, 17, 10, 30));
    expect(t, contains('17/12/2026'));
    expect(t, contains('10:30'));
  });
  test('tamaño de archivo legible', () {
    expect(fmtTamano(512), '512 B');
    expect(fmtTamano(2048), '2 KB');
    expect(fmtTamano(10 * 1024 * 1024), '10,0 MB');
  });
}
