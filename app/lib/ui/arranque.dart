import 'dart:io';

import '../datos/base_datos.dart';
import '../datos/conexion.dart';
import '../datos/migraciones.dart';
import '../servicios/auth_servicio.dart';
import '../servicios/bandeja_servicio.dart';
import '../servicios/cierre_servicio.dart';
import '../servicios/radicacion_servicio.dart';

/// Servicios compartidos por todas las pantallas.
class Servicios {
  final BaseDatos bd;
  final AuthServicio auth;
  final RadicacionServicio radicacion;
  final BandejaServicio bandeja;
  final CierreServicio cierre;

  /// Nombre del PC, para el registro de actividad.
  final String equipo;

  Servicios(this.bd, {required this.equipo})
      : auth = AuthServicio(bd),
        radicacion = RadicacionServicio(bd),
        bandeja = BandejaServicio(bd),
        cierre = CierreServicio(bd);
}

/// Conecta con MySQL, aplica las migraciones y crea los servicios.
Future<Servicios> iniciarServicios() async {
  final ruta = Platform.environment['CORR_CONEXION'] ?? rutaConexionPorDefecto;
  final config = await ConfigConexion.desdeArchivo(ruta);
  final bd = await BaseDatos.abrir(config);
  try {
    await aplicarMigraciones(bd);
  } catch (_) {
    await bd.cerrar();
    rethrow;
  }
  return Servicios(bd, equipo: Platform.localHostname);
}
