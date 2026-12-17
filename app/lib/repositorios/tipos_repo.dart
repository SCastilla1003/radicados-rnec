import '../datos/base_datos.dart';
import '../dominio/modelos.dart';

Future<List<TipoSolicitud>> tiposActivos(Ejecutor e) async {
  final filas = await e.consultar(
      'SELECT id, nombre, plazo_dias_habiles FROM tipos_solicitud '
      'WHERE activo = 1 ORDER BY id');
  return [
    for (final f in filas)
      TipoSolicitud(
        id: f['id'] as int,
        nombre: f['nombre'] as String,
        plazoDiasHabiles: f['plazo_dias_habiles'] as int,
      ),
  ];
}
