import '../datos/base_datos.dart';
import '../dominio/dias_habiles.dart';

/// Calendario hábil con los días no hábiles que registró el Admin.
Future<CalendarioHabil> cargarCalendario(Ejecutor e) async {
  final filas = await e.consultar('SELECT fecha FROM dias_no_habiles');
  return CalendarioHabil(
      diasNoHabilesExtra: {for (final f in filas) f['fecha'] as DateTime});
}
