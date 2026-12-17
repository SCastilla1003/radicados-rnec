import 'dart:convert';
import 'dart:io';

/// Ruta por defecto del archivo de conexión. La variable de entorno
/// `CORR_CONEXION` la reemplaza.
const rutaConexionPorDefecto =
    r'C:\ProgramData\CorrespondenciaRNEC\conexion.json';

/// Datos para conectarse a MySQL.
class ConfigConexion {
  final String host;
  final int puerto;
  final String usuario;
  final String contrasena;

  /// Nombre de la base de datos; vacío para conectarse sin elegir una.
  final String baseDatos;

  const ConfigConexion({
    required this.host,
    required this.puerto,
    required this.usuario,
    required this.contrasena,
    required this.baseDatos,
  });

  factory ConfigConexion.desdeJson(Map<String, dynamic> j) => ConfigConexion(
        host: j['host'] as String,
        puerto: (j['puerto'] as num).toInt(),
        usuario: j['usuario'] as String,
        contrasena: j['contrasena'] as String,
        baseDatos: j['baseDatos'] as String,
      );

  static Future<ConfigConexion> desdeArchivo(String ruta) async {
    final texto = await File(ruta).readAsString();
    return ConfigConexion.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  /// La misma conexión, sin base de datos seleccionada.
  ConfigConexion sinBaseDatos() => ConfigConexion(
        host: host,
        puerto: puerto,
        usuario: usuario,
        contrasena: contrasena,
        baseDatos: '',
      );
}
