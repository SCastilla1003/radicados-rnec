import '../datos/base_datos.dart';
import '../dominio/textos.dart';

/// Agrega un evento al registro de actividad (solo inserción). El detalle y
/// el equipo se recortan al largo de sus columnas: el registro nunca debe
/// hacer fallar la acción que registra.
Future<void> registrarActividad(
  Ejecutor e, {
  int? usuarioId,
  required String evento,
  String detalle = '',
  required String equipo,
}) =>
    e.ejecutar(
      'INSERT INTO actividad (usuario_id, evento, detalle, equipo) '
      'VALUES (:u, :evento, :detalle, :equipo)',
      {
        'u': usuarioId,
        'evento': evento,
        'detalle': recortar(detalle, 500),
        'equipo': recortar(equipo, 100),
      },
    );
