import '../datos/base_datos.dart';

/// Agrega un evento al registro de actividad (solo inserción).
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
      {'u': usuarioId, 'evento': evento, 'detalle': detalle, 'equipo': equipo},
    );
