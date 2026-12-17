import 'dart:typed_data';

import 'package:correspondencia/datos/base_datos.dart';
import 'package:correspondencia/dominio/modelos.dart';
import 'package:correspondencia/repositorios/solicitudes_repo.dart';
import 'package:correspondencia/servicios/bandeja_servicio.dart';
import 'package:correspondencia/servicios/cierre_servicio.dart';
import 'package:correspondencia/servicios/radicacion_servicio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo_bd.dart';

void main() {
  late BaseDatos bd;
  late Usuario ana;
  late CierreServicio cierre;
  late Solicitud caso;

  setUp(() async {
    bd = await bdDePruebaMigrada();
    ana = await crearSecretarioPrueba(bd);
    cierre = CierreServicio(bd);
    caso = await RadicacionServicio(bd).radicar(
        DatosRadicacion(
          remitenteNombre: 'Pedro',
          medioIngreso: MedioIngreso.fisico,
          tipoSolicitudId: 1,
          asunto: 'Copia',
          plazoDiasHabiles: 15,
          nombreArchivoPdf: 'solicitud.pdf',
          bytesPdf: pdfPrueba(),
        ),
        ana);
  });
  tearDown(() => bd.cerrar());

  Future<String> cerrar({Uint8List? respuesta}) => cierre.cerrarEntregaFisica(
        solicitudId: caso.id,
        nombrePdfRespuesta: 'respuesta.pdf',
        bytesRespuesta: respuesta ?? pdfPrueba('respuesta'),
        nombrePdfRecibido: 'recibido.pdf',
        bytesRecibido: pdfPrueba('recibido'),
        quien: ana,
      );

  Matcher error(String m) =>
      throwsA(isA<ErrorValidacion>().having((e) => e.mensaje, 'mensaje', m));

  test('cierra con radicado de salida, documentos y bitácora', () async {
    final sal = await cerrar();
    final anio = caso.fechaIngreso.year;
    expect(sal, 'SAL-$anio-0001');
    final s = await SolicitudesRepo(bd).obtener(caso.id);
    expect(s.estado, EstadoSolicitud.cerrado);
    expect(s.medioEntrega, MedioEntrega.fisico);
    expect(s.fechaCierre, isNotNull);
    expect(s.radicadoSalida, sal);
    final f = await bd.consultar(
        'SELECT cerrado_por FROM solicitudes WHERE id = :id', {'id': caso.id});
    expect(f.single['cerrado_por'], ana.id);

    final docs = await SolicitudesRepo(bd).documentos(caso.id);
    expect(docs.map((d) => d.clase).toList(), [
      ClaseDocumento.entrada,
      ClaseDocumento.respuesta,
      ClaseDocumento.recibidoFisico,
    ]);

    final seg = await SolicitudesRepo(bd).seguimientos(caso.id);
    expect(seg.last.accion, AccionSeguimiento.cierre);
    expect(seg.last.comentario,
        'Cerrado con radicado de salida SAL-$anio-0001. Entregado en físico.');
  });

  test('no se cierra dos veces ni admite notas', () async {
    await cerrar();
    await expectLater(cerrar(), error('El caso ya está cerrado.'));
    await expectLater(BandejaServicio(bd).agregarNota(caso.id, 'hola', ana),
        error('El caso está cerrado.'));
  });

  test('un PDF de respuesta inválido no cierra', () async {
    await expectLater(cerrar(respuesta: Uint8List.fromList([1, 2, 3])),
        error('El archivo no es un PDF válido.'));
    final s = await SolicitudesRepo(bd).obtener(caso.id);
    expect(s.estado, EstadoSolicitud.enTramite);
  });

  test('dos cierres simultáneos: solo uno gana y no se gasta otro SAL', () async {
    Future<Object> intento() async {
      try {
        return await cerrar();
      } catch (e) {
        return e;
      }
    }

    final resultados = await Future.wait([intento(), intento()]);
    expect(resultados.whereType<String>().length, 1);
    expect(resultados.whereType<ErrorValidacion>().length, 1);
    final c = await bd.consultar(
        "SELECT ultimo FROM consecutivos WHERE tipo = 'SAL'");
    expect(c.single['ultimo'], 1);
  });
}
