import 'package:correspondencia/datos/base_datos.dart';
import 'package:correspondencia/dominio/modelos.dart';
import 'package:correspondencia/dominio/semaforo.dart';
import 'package:correspondencia/repositorios/solicitudes_repo.dart';
import 'package:correspondencia/servicios/bandeja_servicio.dart';
import 'package:correspondencia/servicios/radicacion_servicio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo_bd.dart';

void main() {
  late BaseDatos bd;
  late Usuario ana;
  late BandejaServicio bandeja;
  late Map<String, Solicitud> casos;
  final hoy = DateTime(2027, 1, 7);

  Future<Solicitud> radicar(String remitente, String asunto) =>
      RadicacionServicio(bd).radicar(
          DatosRadicacion(
            remitenteNombre: remitente,
            medioIngreso: MedioIngreso.correo,
            tipoSolicitudId: 1,
            asunto: asunto,
            plazoDiasHabiles: 15,
            nombreArchivoPdf: 'a.pdf',
            bytesPdf: pdfPrueba(remitente),
          ),
          ana);

  setUp(() async {
    bd = await bdDePruebaMigrada();
    ana = await crearSecretarioPrueba(bd);
    bandeja = BandejaServicio(bd);
    casos = {
      'A': await radicar('Ana Pérez', 'Descuento 50% en copias'),
      'B': await radicar('Bruno Díaz', 'Registro civil'),
      'C': await radicar('Carla Ruiz', 'Cédula de ciudadanía'),
      'D': await radicar('Diego López', 'Tarjeta de identidad'),
    };
    Future<void> limite(String k, String fecha) => bd.ejecutar(
        'UPDATE solicitudes SET fecha_limite = :f WHERE id = :id',
        {'f': fecha, 'id': casos[k]!.id});
    await limite('A', '2027-01-06');
    await limite('B', '2027-01-12');
    await limite('C', '2027-01-20');
    await limite('D', '2027-01-15');
    await bd.ejecutar(
        "UPDATE solicitudes SET fecha_ingreso = '2026-12-01 09:00:00' WHERE id = :id",
        {'id': casos['A']!.id});
    await bd.ejecutar('UPDATE solicitudes SET tipo_solicitud_id = 3 WHERE id = :id',
        {'id': casos['C']!.id});
    await bd.ejecutar(
        "UPDATE solicitudes SET estado = 'CERRADO', fecha_cierre = NOW() WHERE id = :id",
        {'id': casos['D']!.id});
  });
  tearDown(() => bd.cerrar());

  Future<List<String>> remitentes(FiltroRapido r,
      [FiltroBandeja f = const FiltroBandeja()]) async {
    final b = await bandeja.cargar(r, f, hoy: hoy);
    return b.items.map((i) => i.resumen.remitenteNombre.split(' ').first).toList();
  }

  test('todos, con contadores de por vencer y vencidas', () async {
    final b = await bandeja.cargar(FiltroRapido.todos, const FiltroBandeja(), hoy: hoy);
    expect(b.items.length, 4);
    expect(b.porVencer, 1);
    expect(b.vencidas, 1);
  });

  test('filtros rápidos y semáforo', () async {
    expect(await remitentes(FiltroRapido.porVencer), ['Bruno']);
    expect(await remitentes(FiltroRapido.vencidos), ['Ana']);
    expect(await remitentes(FiltroRapido.enTramite), ['Ana', 'Bruno', 'Carla']);
    final cerrados =
        await bandeja.cargar(FiltroRapido.cerrados, const FiltroBandeja(), hoy: hoy);
    expect(cerrados.items.single.resumen.remitenteNombre, 'Diego López');
    expect(cerrados.items.single.semaforo, ColorSemaforo.gris);
    expect(cerrados.porVencer, 1);
    expect(cerrados.vencidas, 1);
    final todos = await bandeja.cargar(FiltroRapido.todos, const FiltroBandeja(), hoy: hoy);
    expect(todos.items.map((i) => i.semaforo).toList(), [
      ColorSemaforo.rojo,
      ColorSemaforo.amarillo,
      ColorSemaforo.verde,
      ColorSemaforo.gris,
    ]);
  });

  test('búsqueda por radicado, remitente y asunto', () async {
    final radC = casos['C']!.radicadoEntrada;
    expect(await remitentes(FiltroRapido.todos, FiltroBandeja(texto: radC)), ['Carla']);
    expect(await remitentes(FiltroRapido.todos, const FiltroBandeja(texto: 'bruno')),
        ['Bruno']);
    expect(await remitentes(FiltroRapido.todos, const FiltroBandeja(texto: 'cedula')),
        ['Carla']);
  });

  test('caracteres especiales se buscan literalmente', () async {
    expect(await remitentes(FiltroRapido.todos, const FiltroBandeja(texto: '50%')),
        ['Ana']);
    expect(await remitentes(FiltroRapido.todos, const FiltroBandeja(texto: '50_')),
        isEmpty);
    expect(await remitentes(FiltroRapido.todos, const FiltroBandeja(texto: "'")),
        isEmpty);
    expect(await remitentes(FiltroRapido.todos, const FiltroBandeja(texto: r'\')),
        isEmpty);
  });

  test('filtro de fechas incluye ambos extremos y filtro de tipo', () async {
    final dia = DateTime(2026, 12, 1);
    expect(
        await remitentes(FiltroRapido.todos, FiltroBandeja(desde: dia, hasta: dia)),
        ['Ana']);
    expect(await remitentes(FiltroRapido.todos, const FiltroBandeja(tipoId: 3)),
        ['Carla']);
  });

  test('detalle: solicitud, documentos sin contenido y contenido aparte', () async {
    final repo = SolicitudesRepo(bd);
    final s = await repo.obtener(casos['B']!.id);
    expect(s.remitenteNombre, 'Bruno Díaz');
    final docs = await repo.documentos(s.id);
    expect(docs.single.clase, ClaseDocumento.entrada);
    expect(docs.single.nombreArchivo, 'a.pdf');
    expect(await repo.contenidoDocumento(docs.single.id), pdfPrueba('Bruno Díaz'));
  });

  test('notas en la bitácora', () async {
    final id = casos['B']!.id;
    await bandeja.agregarNota(id, '  Se pidió copia al archivo  ', ana);
    final seg = await SolicitudesRepo(bd).seguimientos(id);
    expect(seg.map((s) => s.accion).toList(),
        [AccionSeguimiento.radicacion, AccionSeguimiento.nota]);
    expect(seg.last.comentario, 'Se pidió copia al archivo');
    expect(seg.last.usuarioNombre, 'Ana Gómez');
  });

  test('validaciones de notas', () async {
    final id = casos['B']!.id;
    Matcher error(String m) =>
        throwsA(isA<ErrorValidacion>().having((e) => e.mensaje, 'mensaje', m));
    await expectLater(bandeja.agregarNota(id, '   ', ana), error('Escriba la nota.'));
    await expectLater(bandeja.agregarNota(id, 'x' * 2001, ana),
        error('La nota no puede superar 2000 caracteres.'));
    await expectLater(bandeja.agregarNota(casos['D']!.id, 'hola', ana),
        error('El caso está cerrado.'));
  });
}
