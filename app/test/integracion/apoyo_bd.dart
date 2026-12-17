import 'dart:typed_data';
import 'package:correspondencia/dominio/modelos.dart';
import 'package:correspondencia/repositorios/usuarios_repo.dart';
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

/// Crea un usuario Secretario de prueba.
Future<Usuario> crearSecretarioPrueba(BaseDatos bd,
    {String usuario = 'ana', String nombre = 'Ana Gómez'}) async {
  final id = await UsuariosRepo(bd).insertar(
      nombre: nombre, usuario: usuario, hashContrasena: 'x', rol: Rol.secretario);
  return Usuario(
      id: id, nombre: nombre, usuario: usuario, rol: Rol.secretario, activo: true);
}

/// Bytes de un PDF mínimo válido para pruebas.
Uint8List pdfPrueba([String texto = 'prueba']) =>
    Uint8List.fromList('%PDF-1.7\n% $texto\n%%EOF\n'.codeUnits);
