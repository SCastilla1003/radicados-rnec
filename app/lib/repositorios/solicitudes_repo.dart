import '../datos/base_datos.dart';
import '../dominio/modelos.dart';

const _columnasSolicitud = '''
  s.id, s.radicado_entrada, s.fecha_ingreso, s.remitente_nombre,
  s.remitente_correo, s.remitente_telefono, s.medio_ingreso, s.folios,
  s.anexos, s.tipo_solicitud_id, t.nombre AS tipo_nombre, s.asunto,
  s.plazo_dias_habiles, s.fecha_limite, s.estado, s.radicado_salida,
  s.medio_entrega, s.fecha_cierre''';

class SolicitudesRepo {
  final Ejecutor _e;
  SolicitudesRepo(this._e);

  Future<Solicitud> obtener(int id) async {
    final filas = await _e.consultar(
      'SELECT $_columnasSolicitud FROM solicitudes s '
      'JOIN tipos_solicitud t ON t.id = s.tipo_solicitud_id WHERE s.id = :id',
      {'id': id},
    );
    if (filas.isEmpty) throw const ErrorValidacion('La solicitud no existe.');
    return _solicitudDesdeFila(filas.single);
  }
}

Solicitud _solicitudDesdeFila(Map<String, dynamic> f) => Solicitud(
      id: f['id'] as int,
      radicadoEntrada: f['radicado_entrada'] as String,
      fechaIngreso: f['fecha_ingreso'] as DateTime,
      remitenteNombre: f['remitente_nombre'] as String,
      remitenteCorreo: f['remitente_correo'] as String?,
      remitenteTelefono: f['remitente_telefono'] as String?,
      medioIngreso: MedioIngreso.desdeBd(f['medio_ingreso'] as String),
      folios: f['folios'] as int?,
      anexos: f['anexos'] as String?,
      tipoSolicitudId: f['tipo_solicitud_id'] as int,
      tipoNombre: f['tipo_nombre'] as String,
      asunto: f['asunto'] as String,
      plazoDiasHabiles: f['plazo_dias_habiles'] as int,
      fechaLimite: f['fecha_limite'] as DateTime,
      estado: EstadoSolicitud.desdeBd(f['estado'] as String),
      radicadoSalida: f['radicado_salida'] as String?,
      medioEntrega: f['medio_entrega'] == null
          ? null
          : MedioEntrega.desdeBd(f['medio_entrega'] as String),
      fechaCierre: f['fecha_cierre'] as DateTime?,
    );
