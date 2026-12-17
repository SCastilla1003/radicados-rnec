import 'package:correspondencia/datos/migraciones.dart';
import 'package:correspondencia/datos/base_datos.dart';
import 'package:correspondencia/datos/conexion.dart';

const _rutaConfigPrueba = 'test/conexion_test.json';

/// Abre la base de datos de prueba vacía (la borra y la crea de nuevo).
Future<BaseDatos> abrirBdLimpia() async {
  final config = await ConfigConexion.desdeArchivo(_rutaConfigPrueba);
  final admin = await BaseDatos.abrir(config.sinBaseDatos(), maxConexiones: 1);
  try {
    await admin.ejecutar('DROP DATABASE IF EXISTS `${config.baseDatos}`');
    await admin.ejecutar(
      'CREATE DATABASE `${config.baseDatos}` '
      'CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci',
    );
  } finally {
    await admin.cerrar();
  }
  return BaseDatos.abrir(config);
}

/// Base de prueba vacía con todas las migraciones aplicadas.
Future<BaseDatos> bdDePruebaMigrada() async {
  final bd = await abrirBdLimpia();
  await aplicarMigraciones(bd);
  return bd;
}
