import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../datos/base_datos.dart';
import '../dominio/modelos.dart';
import '../dominio/radicado.dart';
import '../dominio/textos.dart';
import '../dominio/validacion_pdf.dart';
import '../repositorios/calendario_repo.dart';
import '../repositorios/consecutivos_repo.dart';
import '../repositorios/solicitudes_repo.dart';

class DatosRadicacion {
  final String remitenteNombre;
  final String? remitenteCorreo;
  final String? remitenteTelefono;
  final MedioIngreso medioIngreso;
  final int tipoSolicitudId;
  final String asunto;
  final int plazoDiasHabiles;
  final int? folios;
  final String? anexos;
  final String nombreArchivoPdf;
  final Uint8List bytesPdf;

  const DatosRadicacion({
    required this.remitenteNombre,
    this.remitenteCorreo,
    this.remitenteTelefono,
    required this.medioIngreso,
    required this.tipoSolicitudId,
    required this.asunto,
    required this.plazoDiasHabiles,
    this.folios,
    this.anexos,
    required this.nombreArchivoPdf,
    required this.bytesPdf,
  });
}

// Largos máximos: iguales a las columnas de la tabla `solicitudes`.
const largoRemitente = 150;
const largoCorreo = 150;
const largoTelefono = 30;
const largoAsunto = 500;
const largoAnexos = 255;
const largoNombreArchivo = 255;

final patronCorreo = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? _vacioANulo(String? s) {
  final t = s?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

/// Mensajes de validación de un correo opcional.
String? validarCorreoOpcional(String? correo) {
  final c = _vacioANulo(correo);
  if (c != null && !patronCorreo.hasMatch(c)) return 'El correo no es válido.';
  return null;
}

/// Devuelve el primer error de los datos, o `null` si son válidos.
String? validarDatosRadicacion(DatosRadicacion d) {
  if (d.remitenteNombre.trim().isEmpty) return 'Escriba el nombre del remitente.';
  final largos = superaLargo(d.remitenteNombre, largoRemitente,
          'El nombre del remitente no puede superar $largoRemitente caracteres.') ??
      superaLargo(d.remitenteCorreo, largoCorreo,
          'El correo no puede superar $largoCorreo caracteres.') ??
      superaLargo(d.remitenteTelefono, largoTelefono,
          'El teléfono no puede superar $largoTelefono caracteres.') ??
      superaLargo(d.asunto, largoAsunto,
          'El asunto no puede superar $largoAsunto caracteres.') ??
      superaLargo(d.anexos, largoAnexos,
          'Los anexos no pueden superar $largoAnexos caracteres.') ??
      superaLargo(d.nombreArchivoPdf, largoNombreArchivo,
          'El nombre del archivo no puede superar $largoNombreArchivo caracteres.');
  if (largos != null) return largos;
  final errorCorreo = validarCorreoOpcional(d.remitenteCorreo);
  if (errorCorreo != null) return errorCorreo;
  if (d.asunto.trim().isEmpty) return 'Escriba el asunto.';
  if (d.plazoDiasHabiles < 1 || d.plazoDiasHabiles > 90) {
    return 'El plazo debe estar entre 1 y 90 días hábiles.';
  }
  if (d.folios != null && d.folios! < 1) return 'Los folios deben ser 1 o más.';
  return validarPdf(d.nombreArchivoPdf, d.bytesPdf);
}

class RadicacionServicio {
  final BaseDatos _bd;
  RadicacionServicio(this._bd);

  Future<Solicitud> radicar(DatosRadicacion d, Usuario quien) async {
    final error = validarDatosRadicacion(d);
    if (error != null) throw ErrorValidacion(error);

    final id = await _bd.transaccion((tx) async {
      final ahora =
          (await tx.consultar('SELECT NOW() AS ahora')).single['ahora'] as DateTime;
      final calendario = await cargarCalendario(tx);
      final numero = await siguienteConsecutivo(tx, 'RAD', ahora.year);
      final radicado = formatearRadicado('RAD', ahora.year, numero);
      await tx.ejecutar(
        'INSERT INTO solicitudes (radicado_entrada, fecha_ingreso, '
        'remitente_nombre, remitente_correo, remitente_telefono, medio_ingreso, '
        'folios, anexos, tipo_solicitud_id, asunto, plazo_dias_habiles, '
        'fecha_limite, creado_por) VALUES (:rad, :fecha, :nombre, :correo, '
        ':tel, :medio, :folios, :anexos, :tipo, :asunto, :plazo, :limite, :quien)',
        {
          'rad': radicado,
          'fecha': ahora,
          'nombre': d.remitenteNombre.trim(),
          'correo': _vacioANulo(d.remitenteCorreo),
          'tel': _vacioANulo(d.remitenteTelefono),
          'medio': d.medioIngreso.bd,
          'folios': d.folios,
          'anexos': _vacioANulo(d.anexos),
          'tipo': d.tipoSolicitudId,
          'asunto': d.asunto.trim(),
          'plazo': d.plazoDiasHabiles,
          'limite': calendario.sumarDiasHabiles(ahora, d.plazoDiasHabiles),
          'quien': quien.id,
        },
      );
      final id = (await tx.consultar(
              'SELECT id FROM solicitudes WHERE radicado_entrada = :r',
              {'r': radicado}))
          .single['id'] as int;
      await insertarDocumento(tx,
          solicitudId: id,
          clase: ClaseDocumento.entrada,
          nombreArchivo: d.nombreArchivoPdf,
          bytes: d.bytesPdf,
          quien: quien);
      await insertarSeguimiento(tx,
          solicitudId: id,
          quien: quien,
          accion: AccionSeguimiento.radicacion,
          comentario: 'Radicado por ${quien.nombre}');
      return id;
    });
    return SolicitudesRepo(_bd).obtener(id);
  }
}

Future<void> insertarDocumento(
  Ejecutor tx, {
  required int solicitudId,
  required ClaseDocumento clase,
  required String nombreArchivo,
  required Uint8List bytes,
  required Usuario quien,
}) =>
    tx.ejecutar(
      'INSERT INTO documentos (solicitud_id, clase, nombre_archivo, '
      'tamano_bytes, sha256, contenido, subido_por) VALUES (:sol, :clase, '
      ':nombre, :tam, :sha, :contenido, :quien)',
      {
        'sol': solicitudId,
        'clase': clase.bd,
        'nombre': nombreArchivo,
        'tam': bytes.length,
        'sha': sha256.convert(bytes).toString(),
        'contenido': bytes,
        'quien': quien.id,
      },
    );

Future<void> insertarSeguimiento(
  Ejecutor tx, {
  required int solicitudId,
  required Usuario quien,
  required AccionSeguimiento accion,
  required String comentario,
}) =>
    tx.ejecutar(
      'INSERT INTO seguimientos (solicitud_id, usuario_id, accion, comentario) '
      'VALUES (:sol, :quien, :accion, :comentario)',
      {
        'sol': solicitudId,
        'quien': quien.id,
        'accion': accion.bd,
        'comentario': comentario,
      },
    );
