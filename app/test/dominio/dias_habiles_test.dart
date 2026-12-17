import 'package:correspondencia/dominio/dias_habiles.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime d(int a, int m, int x) => DateTime(a, m, x);

void main() {
  test('domingo de Pascua', () {
    expect(domingoDePascua(2026), d(2026, 4, 5));
    expect(domingoDePascua(2027), d(2027, 3, 28));
  });

  test('festivos de Colombia 2026', () {
    expect(festivosColombia(2026), {
      d(2026, 1, 1), d(2026, 1, 12), d(2026, 3, 23), d(2026, 4, 2),
      d(2026, 4, 3), d(2026, 5, 1), d(2026, 5, 18), d(2026, 6, 8),
      d(2026, 6, 15), d(2026, 6, 29), d(2026, 7, 20), d(2026, 8, 7),
      d(2026, 8, 17), d(2026, 10, 12), d(2026, 11, 2), d(2026, 11, 16),
      d(2026, 12, 8), d(2026, 12, 25),
    });
  });

  test('15 hábiles desde 17/12/2026 10:30 cruzan Navidad, Año Nuevo y Reyes', () {
    expect(CalendarioHabil().sumarDiasHabiles(DateTime(2026, 12, 17, 10, 30), 15),
        d(2027, 1, 12));
  });

  test('radicado en sábado festivo cuenta desde el siguiente día hábil', () {
    expect(CalendarioHabil().sumarDiasHabiles(d(2026, 8, 15), 1), d(2026, 8, 18));
  });

  test('día no hábil extra', () {
    final c = CalendarioHabil(diasNoHabilesExtra: {d(2026, 12, 18)});
    expect(c.sumarDiasHabiles(d(2026, 12, 17), 1), d(2026, 12, 21));
  });

  test('esHabil', () {
    final c = CalendarioHabil();
    expect(c.esHabil(d(2026, 12, 17)), isTrue);
    expect(c.esHabil(DateTime(2026, 12, 25, 9)), isFalse);
    expect(c.esHabil(d(2026, 12, 19)), isFalse);
  });

  test('días hábiles restantes', () {
    final c = CalendarioHabil();
    final l = d(2027, 1, 12);
    expect(c.diasHabilesRestantes(d(2027, 1, 6), l), 3);
    expect(c.diasHabilesRestantes(d(2027, 1, 7), l), 2);
    expect(c.diasHabilesRestantes(d(2027, 1, 12), l), 0);
    expect(c.diasHabilesRestantes(d(2027, 1, 13), l), -1);
  });
}
