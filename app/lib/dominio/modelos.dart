/// Modelos y enums del dominio. Cada enum conoce su valor en MySQL ([bd]).
library;

T _desdeBd<T extends Enum>(List<T> valores, String Function(T) bd, String v) =>
    valores.firstWhere((e) => bd(e) == v,
        orElse: () => throw ArgumentError('Valor desconocido: $v'));

enum Rol {
  secretario('SECRETARIO', 'Secretario'),
  admin('ADMIN', 'Administrador');

  final String bd;
  final String etiqueta;
  const Rol(this.bd, this.etiqueta);
  static Rol desdeBd(String v) => _desdeBd(values, (e) => e.bd, v);
}

enum EstadoSolicitud {
  enTramite('EN_TRAMITE', 'En trámite'),
  cerrado('CERRADO', 'Cerrado');

  final String bd;
  final String etiqueta;
  const EstadoSolicitud(this.bd, this.etiqueta);
  static EstadoSolicitud desdeBd(String v) => _desdeBd(values, (e) => e.bd, v);
}

enum MedioIngreso {
  fisico('FISICO', 'Físico'),
  correo('CORREO', 'Correo'),
  web('WEB', 'Web'),
  presencial('PRESENCIAL', 'Presencial');

  final String bd;
  final String etiqueta;
  const MedioIngreso(this.bd, this.etiqueta);
  static MedioIngreso desdeBd(String v) => _desdeBd(values, (e) => e.bd, v);
}

enum MedioEntrega {
  correo('CORREO', 'Correo'),
  fisico('FISICO', 'Entregado en físico');

  final String bd;
  final String etiqueta;
  const MedioEntrega(this.bd, this.etiqueta);
  static MedioEntrega desdeBd(String v) => _desdeBd(values, (e) => e.bd, v);
}

enum ClaseDocumento {
  entrada('ENTRADA', 'Solicitud'),
  respuesta('RESPUESTA', 'Respuesta'),
  recibidoFisico('RECIBIDO_FISICO', 'Recibido firmado');

  final String bd;
  final String etiqueta;
  const ClaseDocumento(this.bd, this.etiqueta);
  static ClaseDocumento desdeBd(String v) => _desdeBd(values, (e) => e.bd, v);
}

enum AccionSeguimiento {
  radicacion('RADICACION', 'Radicación'),
  envioAcuse('ENVIO_ACUSE', 'Envío de acuse'),
  nota('NOTA', 'Nota'),
  correccion('CORRECCION', 'Corrección'),
  envioCorreo('ENVIO_CORREO', 'Envío de respuesta'),
  cierre('CIERRE', 'Cierre'),
  reapertura('REAPERTURA', 'Reapertura');

  final String bd;
  final String etiqueta;
  const AccionSeguimiento(this.bd, this.etiqueta);
  static AccionSeguimiento desdeBd(String v) =>
      _desdeBd(values, (e) => e.bd, v);
}

class Usuario {
  final int id;
  final String nombre;
  final String usuario;
  final Rol rol;
  final bool activo;
  const Usuario({
    required this.id,
    required this.nombre,
    required this.usuario,
    required this.rol,
    required this.activo,
  });
}

class TipoSolicitud {
  final int id;
  final String nombre;
  final int plazoDiasHabiles;
  const TipoSolicitud(
      {required this.id, required this.nombre, required this.plazoDiasHabiles});
}

class Solicitud {
  final int id;
  final String radicadoEntrada;
  final DateTime fechaIngreso;
  final String remitenteNombre;
  final String? remitenteCorreo;
  final String? remitenteTelefono;
  final MedioIngreso medioIngreso;
  final int? folios;
  final String? anexos;
  final int tipoSolicitudId;
  final String tipoNombre;
  final String asunto;
  final int plazoDiasHabiles;
  final DateTime fechaLimite;
  final EstadoSolicitud estado;
  final String? radicadoSalida;
  final MedioEntrega? medioEntrega;
  final DateTime? fechaCierre;

  const Solicitud({
    required this.id,
    required this.radicadoEntrada,
    required this.fechaIngreso,
    required this.remitenteNombre,
    this.remitenteCorreo,
    this.remitenteTelefono,
    required this.medioIngreso,
    this.folios,
    this.anexos,
    required this.tipoSolicitudId,
    required this.tipoNombre,
    required this.asunto,
    required this.plazoDiasHabiles,
    required this.fechaLimite,
    required this.estado,
    this.radicadoSalida,
    this.medioEntrega,
    this.fechaCierre,
  });
}

class ResumenSolicitud {
  final int id;
  final String radicadoEntrada;
  final DateTime fechaIngreso;
  final String remitenteNombre;
  final String asunto;
  final String tipoNombre;
  final DateTime fechaLimite;
  final EstadoSolicitud estado;
  final String? radicadoSalida;

  const ResumenSolicitud({
    required this.id,
    required this.radicadoEntrada,
    required this.fechaIngreso,
    required this.remitenteNombre,
    required this.asunto,
    required this.tipoNombre,
    required this.fechaLimite,
    required this.estado,
    this.radicadoSalida,
  });
}

class DocumentoInfo {
  final int id;
  final ClaseDocumento clase;
  final String nombreArchivo;
  final int tamanoBytes;
  final String sha256;
  final int version;
  final DateTime subidoEn;

  const DocumentoInfo({
    required this.id,
    required this.clase,
    required this.nombreArchivo,
    required this.tamanoBytes,
    required this.sha256,
    required this.version,
    required this.subidoEn,
  });
}

class Seguimiento {
  final int id;
  final AccionSeguimiento accion;
  final String comentario;
  final String usuarioNombre;
  final DateTime fechaHora;

  const Seguimiento({
    required this.id,
    required this.accion,
    required this.comentario,
    required this.usuarioNombre,
    required this.fechaHora,
  });
}

/// Error con un mensaje listo para mostrar al usuario.
class ErrorValidacion implements Exception {
  final String mensaje;
  const ErrorValidacion(this.mensaje);
  @override
  String toString() => mensaje;
}
