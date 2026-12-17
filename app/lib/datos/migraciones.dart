import 'base_datos.dart';
import 'sql/m001_esquema_inicial.dart';

/// Migraciones en orden: la posición + 1 es el número de versión.
const _migraciones = <String>[m001EsquemaInicial];

/// Aplica las migraciones pendientes y devuelve la versión del esquema.
Future<int> aplicarMigraciones(BaseDatos bd) async {
  var version = await _versionActual(bd);
  for (var n = version + 1; n <= _migraciones.length; n++) {
    final sentencias = _migraciones[n - 1]
        .split(RegExp(r'^-- @@\s*$', multiLine: true))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    for (final s in sentencias) {
      await bd.ejecutar(s);
    }
    await bd.ejecutar(
      'INSERT INTO configuracion (clave, valor) VALUES '
      "('version_esquema', :v) ON DUPLICATE KEY UPDATE valor = :v2",
      {'v': '$n', 'v2': '$n'},
    );
    version = n;
  }
  return version;
}

Future<int> _versionActual(BaseDatos bd) async {
  final existe = await bd.consultar(
    'SELECT COUNT(*) AS n FROM information_schema.tables '
    "WHERE table_schema = DATABASE() AND table_name = 'configuracion'",
  );
  if (existe.single['n'] == 0) return 0;
  final filas = await bd.consultar(
      "SELECT valor FROM configuracion WHERE clave = 'version_esquema'");
  return filas.isEmpty ? 0 : int.parse(filas.single['valor'] as String);
}
