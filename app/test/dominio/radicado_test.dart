import 'package:correspondencia/dominio/radicado.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formato de radicados', () {
    expect(formatearRadicado('RAD', 2026, 1), 'RAD-2026-0001');
    expect(formatearRadicado('SAL', 2027, 42), 'SAL-2027-0042');
    expect(formatearRadicado('RAD', 2026, 12345), 'RAD-2026-12345');
  });
}
