import 'package:correspondencia/dominio/dias_habiles.dart';
import 'package:correspondencia/dominio/semaforo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final c = CalendarioHabil();
  final limite = DateTime(2027, 1, 12);
  ColorSemaforo s(DateTime hoy, {bool cerrado = false}) => calcularSemaforo(
      hoy: hoy, fechaLimite: limite, cerrado: cerrado, calendario: c);

  test('verde con más de 2 días hábiles', () {
    expect(s(DateTime(2027, 1, 6)), ColorSemaforo.verde);
  });
  test('amarillo con 2 días o menos, incluido el día del vencimiento', () {
    expect(s(DateTime(2027, 1, 7)), ColorSemaforo.amarillo);
    expect(s(DateTime(2027, 1, 12, 17, 59)), ColorSemaforo.amarillo);
  });
  test('rojo vencido', () {
    expect(s(DateTime(2027, 1, 13)), ColorSemaforo.rojo);
  });
  test('gris cerrado', () {
    expect(s(DateTime(2027, 1, 13), cerrado: true), ColorSemaforo.gris);
  });
  test('etiquetas', () {
    expect(ColorSemaforo.values.map((e) => e.etiqueta).toList(),
        ['A tiempo', 'Por vencer', 'Vencido', 'Cerrado']);
  });
}
