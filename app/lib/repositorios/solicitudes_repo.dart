import 'dart:typed_data';

import '../datos/base_datos.dart';
import '../dominio/modelos.dart';

/// Filtros de búsqueda de la bandeja. Las fechas filtran `fecha_ingreso`
/// e incluyen los dos extremos.
class FiltroBandeja {
  final String? texto;
  final DateTime? desde;
  final DateTime? hasta;
  final int? tipoId;
  const FiltroBandeja({this.texto, this.desde, this.hasta, this.tipoId});

  bool get vacio =>
      (texto == null || texto!.trim().isEmpty) &&
      desde == null &&
      hasta == null &&
      tipoId == null;
}

/// Escapa los comodines de LIKE para buscar el texto literalmente.
String escaparLike(String texto) => texto
    .replaceAll(r'\', r'\\')
    .replaceAll('%', r'\%')
    .replaceAll('_', r'\_');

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

  /// Lista para la bandeja (nunca lee el contenido de los PDF). Primero los
  /// casos en trámite por fecha límite y luego los cerrados, el más reciente
  /// primero.
  Future<List<ResumenSolicitud>> listar(FiltroBandeja f) async {
    final condiciones = <String>[];
    final p = <String, dynamic>{};
    final texto = f.texto?.trim() ?? '';
    if (texto.isNotEmpty) {
      condiciones.add("(s.radicado_entrada LIKE :t ESCAPE '\\\\' OR "
          "s.radicado_salida LIKE :t2 ESCAPE '\\\\' OR "
          "s.remitente_nombre LIKE :t3 ESCAPE '\\\\' OR "
          "s.asunto LIKE :t4 ESCAPE '\\\\')");
      final patron = '%${escaparLike(texto)}%';
      p.addAll({'t': patron, 't2': patron, 't3': patron, 't4': patron});
    }
    if (f.desde != null) {
      condiciones.add('s.fecha_ingreso >= :desde');
      p['desde'] = DateTime(f.desde!.year, f.desde!.month, f.desde!.day);
    }
    if (f.hasta != null) {
      condiciones.add('s.fecha_ingreso < :hasta');
      p['hasta'] = DateTime(f.hasta!.year, f.hasta!.month, f.hasta!.day + 1);
    }
    if (f.tipoId != null) {
      condiciones.add('s.tipo_solicitud_id = :tipo');
      p['tipo'] = f.tipoId;
    }
    final where =
        condiciones.isEmpty ? '' : 'WHERE ${condiciones.join(' AND ')}';
    final filas = await _e.consultar(
      'SELECT s.id, s.radicado_entrada, s.fecha_ingreso, s.remitente_nombre, '
      's.asunto, t.nombre AS tipo_nombre, s.fecha_limite, s.estado, '
      's.radicado_salida FROM solicitudes s '
      'JOIN tipos_solicitud t ON t.id = s.tipo_solicitud_id $where '
      "ORDER BY s.estado = 'CERRADO', "
      "CASE WHEN s.estado = 'EN_TRAMITE' THEN s.fecha_limite END, "
      's.fecha_cierre DESC, s.id',
      p,
    );
    return [
      for (final r in filas)
        ResumenSolicitud(
          id: r['id'] as int,
          radicadoEntrada: r['radicado_entrada'] as String,
          fechaIngreso: r['fecha_ingreso'] as DateTime,
          remitenteNombre: r['remitente_nombre'] as String,
          asunto: r['asunto'] as String,
          tipoNombre: r['tipo_nombre'] as String,
          fechaLimite: r['fecha_limite'] as DateTime,
          estado: EstadoSolicitud.desdeBd(r['estado'] as String),
          radicadoSalida: r['radicado_salida'] as String?,
        ),
    ];
  }

  Future<List<Seguimiento>> seguimientos(int solicitudId) async {
    final filas = await _e.consultar(
      'SELECT g.id, g.accion, g.comentario, g.fecha_hora, u.nombre '
      'FROM seguimientos g JOIN usuarios u ON u.id = g.usuario_id '
      'WHERE g.solicitud_id = :id ORDER BY g.fecha_hora, g.id',
      {'id': solicitudId},
    );
    return [
      for (final r in filas)
        Seguimiento(
          id: r['id'] as int,
          accion: AccionSeguimiento.desdeBd(r['accion'] as String),
          comentario: r['comentario'] as String,
          usuarioNombre: r['nombre'] as String,
          fechaHora: r['fecha_hora'] as DateTime,
        ),
    ];
  }

  Future<List<DocumentoInfo>> documentos(int solicitudId) async {
    final filas = await _e.consultar(
      'SELECT id, clase, nombre_archivo, tamano_bytes, sha256, version, '
      'subido_en FROM documentos WHERE solicitud_id = :id ORDER BY id',
      {'id': solicitudId},
    );
    return [
      for (final r in filas)
        DocumentoInfo(
          id: r['id'] as int,
          clase: ClaseDocumento.desdeBd(r['clase'] as String),
          nombreArchivo: r['nombre_archivo'] as String,
          tamanoBytes: r['tamano_bytes'] as int,
          sha256: r['sha256'] as String,
          version: r['version'] as int,
          subidoEn: r['subido_en'] as DateTime,
        ),
    ];
  }

  Future<Uint8List> contenidoDocumento(int documentoId) async {
    final filas = await _e.consultar(
        'SELECT contenido FROM documentos WHERE id = :id', {'id': documentoId});
    if (filas.isEmpty) throw const ErrorValidacion('El documento no existe.');
    return filas.single['contenido'] as Uint8List;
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
