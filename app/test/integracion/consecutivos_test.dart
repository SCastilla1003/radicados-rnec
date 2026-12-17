import 'package:correspondencia/datos/base_datos.dart';
import 'package:correspondencia/repositorios/consecutivos_repo.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo_bd.dart';

void main() {
  late BaseDatos bd;
  setUp(() async => bd = await bdDePruebaMigrada());
  tearDown(() => bd.cerrar());

  Future<int> siguiente(String tipo, int anio) =>
      bd.transaccion((tx) => siguienteConsecutivo(tx, tipo, anio));

  test('consecutivo independiente por año y tipo', () async {
    expect(await siguiente('RAD', 2026), 1);
    expect(await siguiente('RAD', 2026), 2);
    expect(await siguiente('SAL', 2026), 1);
    // Primer radicado de un año nuevo (punto 4 de la revisión).
    expect(await siguiente('RAD', 2027), 1);
    expect(await siguiente('RAD', 2026), 3);
  });

  test('20 transacciones simultáneas no repiten número', () async {
    final numeros =
        await Future.wait(List.generate(20, (_) => siguiente('RAD', 2026)));
    expect(numeros.toSet(), {for (var i = 1; i <= 20; i++) i});
  });

  test('un rollback no gasta el número', () async {
    await expectLater(
      bd.transaccion((tx) async {
        await siguienteConsecutivo(tx, 'RAD', 2026);
        throw StateError('falla');
      }),
      throwsStateError,
    );
    expect(await siguiente('RAD', 2026), 1);
  });
}
