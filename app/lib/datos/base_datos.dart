import 'dart:typed_data';

import 'package:mysql_client_plus/mysql_client_plus.dart';
import 'package:mysql_client_plus/mysql_protocol.dart';

import 'conexion.dart';

/// Algo que puede ejecutar SQL: la base de datos o una transacción abierta.
///
/// Los parámetros van con nombre (`:nombre`). Al leer, los BLOB llegan como
/// [Uint8List], las fechas como [DateTime] y los enteros como [int].
abstract class Ejecutor {
  Future<List<Map<String, dynamic>>> consultar(String sql,
      [Map<String, dynamic>? p]);

  /// Devuelve el número de filas afectadas.
  Future<int> ejecutar(String sql, [Map<String, dynamic>? p]);
}

class BaseDatos implements Ejecutor {
  final MySQLConnectionPool _pool;

  BaseDatos._(this._pool);

  static Future<BaseDatos> abrir(ConfigConexion c,
      {int maxConexiones = 5}) async {
    final pool = MySQLConnectionPool(
      host: c.host,
      port: c.puerto,
      userName: c.usuario,
      password: c.contrasena,
      maxConnections: maxConexiones,
      databaseName: c.baseDatos.isEmpty ? null : c.baseDatos,
      secure: false,
      allowPublicKeyRetrieval: true,
      collation: 'utf8mb4_0900_ai_ci',
    );
    final bd = BaseDatos._(pool);
    // Conecta de una vez para fallar temprano si MySQL no responde.
    await bd.consultar('SELECT 1');
    return bd;
  }

  @override
  Future<List<Map<String, dynamic>>> consultar(String sql,
          [Map<String, dynamic>? p]) =>
      _pool.withConnection((c) => _consultar(c, sql, p));

  @override
  Future<int> ejecutar(String sql, [Map<String, dynamic>? p]) =>
      _pool.withConnection((c) => _ejecutar(c, sql, p));

  /// Ejecuta [fn] en una transacción sobre una sola conexión. Si [fn] lanza
  /// una excepción, hace rollback y la vuelve a lanzar.
  Future<T> transaccion<T>(Future<T> Function(Ejecutor tx) fn) =>
      _pool.transactional((c) => fn(_EjecutorConexion(c)));

  Future<void> cerrar() => _pool.close();
}

class _EjecutorConexion implements Ejecutor {
  final MySQLConnection _c;
  _EjecutorConexion(this._c);

  @override
  Future<List<Map<String, dynamic>>> consultar(String sql,
          [Map<String, dynamic>? p]) =>
      _consultar(_c, sql, p);

  @override
  Future<int> ejecutar(String sql, [Map<String, dynamic>? p]) =>
      _ejecutar(_c, sql, p);
}

final _patronParametro = RegExp(r"'(?:[^'\\]|\\.)*'|:([A-Za-z_][A-Za-z0-9_]*)");

/// Convierte `:nombre` en `?` y devuelve los valores en orden.
(String, List<dynamic>) _aPosicional(String sql, Map<String, dynamic> p) {
  final valores = <dynamic>[];
  final convertido = sql.replaceAllMapped(_patronParametro, (m) {
    final nombre = m.group(1);
    if (nombre == null) return m.group(0)!; // texto entre comillas
    if (!p.containsKey(nombre)) {
      throw ArgumentError('Falta el parámetro :$nombre');
    }
    valores.add(p[nombre]);
    return '?';
  });
  return (convertido, valores);
}

Future<IResultSet> _correr(
    MySQLConnection c, String sql, Map<String, dynamic>? p) async {
  if (p == null || p.isEmpty) {
    return c.execute(sql);
  }
  final (q, valores) = _aPosicional(sql, p);
  final stmt = await c.prepare(q);
  try {
    return await stmt.execute(valores.map(_valorParametro).toList());
  } finally {
    await stmt.deallocate();
  }
}

dynamic _valorParametro(dynamic v) => v is bool ? (v ? 1 : 0) : v;

Future<List<Map<String, dynamic>>> _consultar(
    MySQLConnection c, String sql, Map<String, dynamic>? p) async {
  // Siempre por sentencia preparada para que los BLOB lleguen en binario.
  final (q, valores) = _aPosicional(sql, p ?? const {});
  final stmt = await c.prepare(q);
  try {
    final r = await stmt.execute(valores.map(_valorParametro).toList());
    final cols = r.cols.toList();
    return [
      for (final fila in r.rows)
        {
          for (var i = 0; i < cols.length; i++)
            cols[i].name: _convertir(cols[i].type.intVal, fila.colAt(i)),
        }
    ];
  } finally {
    await stmt.deallocate();
  }
}

Future<int> _ejecutar(
    MySQLConnection c, String sql, Map<String, dynamic>? p) async {
  final r = await _correr(c, sql, p);
  return r.affectedRows.toInt();
}

dynamic _convertir(int tipo, dynamic v) {
  if (v == null) return null;
  switch (tipo) {
    case mysqlColumnTypeTiny:
    case mysqlColumnTypeShort:
    case mysqlColumnTypeLong:
    case mysqlColumnTypeLongLong:
    case mysqlColumnTypeInt24:
    case mysqlColumnTypeYear:
      return v is int ? v : int.parse(v.toString());
    case mysqlColumnTypeDate:
    case mysqlColumnTypeNewDate:
    case mysqlColumnTypeDateTime:
    case mysqlColumnTypeDateTime2:
    case mysqlColumnTypeTimestamp:
    case mysqlColumnTypeTimestamp2:
      return v is DateTime ? v : DateTime.parse(v.toString());
    case mysqlColumnTypeTinyBlob:
    case mysqlColumnTypeMediumBlob:
    case mysqlColumnTypeLongBlob:
    case mysqlColumnTypeBlob:
      // TEXT también viaja como BLOB; solo los binarios llegan como bytes.
      return v;
    default:
      return v is Uint8List ? v : v.toString();
  }
}
