import '../datos/base_datos.dart';

/// Toma el siguiente número del consecutivo [tipo] (`RAD` o `SAL`) de [anio].
/// Debe llamarse dentro de una transacción: la fila queda bloqueada hasta el
/// commit, así que dos radicaciones simultáneas nunca obtienen el mismo número
/// y un rollback devuelve el número.
Future<int> siguienteConsecutivo(Ejecutor tx, String tipo, int anio) async {
  await tx.ejecutar(
    'INSERT INTO consecutivos (anio, tipo, ultimo) '
    'VALUES (:anio, :tipo, LAST_INSERT_ID(1)) '
    'ON DUPLICATE KEY UPDATE ultimo = LAST_INSERT_ID(ultimo + 1)',
    {'anio': anio, 'tipo': tipo},
  );
  final filas = await tx.consultar('SELECT LAST_INSERT_ID() AS n');
  return filas.single['n'] as int;
}
