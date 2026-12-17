import 'dart:typed_data';

import '../datos/base_datos.dart';
import '../dominio/modelos.dart';
import '../dominio/radicado.dart';
import '../dominio/validacion_pdf.dart';
import '../repositorios/consecutivos_repo.dart';
import 'radicacion_servicio.dart';

class CierreServicio {
  final BaseDatos _bd;
  CierreServicio(this._bd);

  /// Cierra el caso con entrega en físico y devuelve el radicado de salida.
  Future<String> cerrarEntregaFisica({
    required int solicitudId,
    required String nombrePdfRespuesta,
    required Uint8List bytesRespuesta,
    required String nombrePdfRecibido,
    required Uint8List bytesRecibido,
    required Usuario quien,
  }) async {
    final errorRespuesta = validarPdf(nombrePdfRespuesta, bytesRespuesta);
    if (errorRespuesta != null) throw ErrorValidacion(errorRespuesta);
    final errorRecibido = validarPdf(nombrePdfRecibido, bytesRecibido);
    if (errorRecibido != null) throw ErrorValidacion(errorRecibido);

    return _bd.transaccion((tx) async {
      final filas = await tx.consultar(
          'SELECT estado FROM solicitudes WHERE id = :id FOR UPDATE',
          {'id': solicitudId});
      if (filas.isEmpty) throw const ErrorValidacion('La solicitud no existe.');
      if (filas.single['estado'] == EstadoSolicitud.cerrado.bd) {
        throw const ErrorValidacion('El caso ya está cerrado.');
      }
      final ahora = (await tx.consultar('SELECT NOW() AS ahora'))
          .single['ahora'] as DateTime;
      final numero = await siguienteConsecutivo(tx, 'SAL', ahora.year);
      final salida = formatearRadicado('SAL', ahora.year, numero);
      await insertarDocumento(tx,
          solicitudId: solicitudId,
          clase: ClaseDocumento.respuesta,
          nombreArchivo: nombrePdfRespuesta,
          bytes: bytesRespuesta,
          quien: quien);
      await insertarDocumento(tx,
          solicitudId: solicitudId,
          clase: ClaseDocumento.recibidoFisico,
          nombreArchivo: nombrePdfRecibido,
          bytes: bytesRecibido,
          quien: quien);
      await tx.ejecutar(
        "UPDATE solicitudes SET estado = 'CERRADO', radicado_salida = :sal, "
        "medio_entrega = 'FISICO', fecha_cierre = :ahora, cerrado_por = :quien "
        'WHERE id = :id',
        {'sal': salida, 'ahora': ahora, 'quien': quien.id, 'id': solicitudId},
      );
      await insertarSeguimiento(tx,
          solicitudId: solicitudId,
          quien: quien,
          accion: AccionSeguimiento.cierre,
          comentario:
              'Cerrado con radicado de salida $salida. Entregado en físico.');
      return salida;
    });
  }
}
