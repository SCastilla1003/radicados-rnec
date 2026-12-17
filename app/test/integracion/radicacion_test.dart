import 'dart:convert';
import 'dart:typed_data';

import 'package:correspondencia/datos/base_datos.dart';
import 'package:correspondencia/dominio/modelos.dart';
import 'package:correspondencia/repositorios/calendario_repo.dart';
import 'package:correspondencia/repositorios/tipos_repo.dart';
import 'package:correspondencia/servicios/radicacion_servicio.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo_bd.dart';

DatosRadicacion datos({
  String remitente = 'Pedro Pérez',
  String? correo = 'pedro@example.com',
  String asunto = 'Solicitud de copia',
  int tipo = 1,
  int plazo = 15,
  int? folios = 2,
  String telefono = '3001234567',
  String? anexos,
  String nombrePdf = 'solicitud.pdf',
  Uint8List? pdf,
}) =>
    DatosRadicacion(
      remitenteNombre: remitente,
      remitenteCorreo: correo,
      remitenteTelefono: telefono,
      medioIngreso: MedioIngreso.fisico,
      tipoSolicitudId: tipo,
      asunto: asunto,
      plazoDiasHabiles: plazo,
      folios: folios,
      anexos: anexos ?? 'Copia de cédula',
      nombreArchivoPdf: nombrePdf,
      bytesPdf: pdf ?? pdfPrueba(),
    );

Matcher errorValidacion(String m) =>
    throwsA(isA<ErrorValidacion>().having((e) => e.mensaje, 'mensaje', m));

void main() {
  late BaseDatos bd;
  late Usuario ana;
  late RadicacionServicio servicio;
  setUp(() async {
    bd = await bdDePruebaMigrada();
    ana = await crearSecretarioPrueba(bd);
    servicio = RadicacionServicio(bd);
  });
  tearDown(() => bd.cerrar());

  Future<int> contar(String tabla) async =>
      (await bd.consultar('SELECT COUNT(*) AS n FROM $tabla')).single['n'] as int;

  test('tipos activos', () async {
    final tipos = await tiposActivos(bd);
    expect(tipos.length, 8);
    expect(tipos.first.nombre, 'Petición general');
    expect(tipos[1].plazoDiasHabiles, 10);
  });

  test('radica con número, fecha límite, documento y bitácora', () async {
    final pdf = pdfPrueba('original');
    final s = await servicio.radicar(datos(pdf: pdf), ana);
    final anio = s.fechaIngreso.year;
    expect(s.radicadoEntrada, 'RAD-$anio-0001');
    expect(s.estado, EstadoSolicitud.enTramite);
    expect(s.tipoNombre, 'Petición general');
    final calendario = await cargarCalendario(bd);
    expect(s.fechaLimite, calendario.sumarDiasHabiles(s.fechaIngreso, 15));

    final docs = await bd.consultar(
        'SELECT clase, sha256, contenido, version FROM documentos WHERE solicitud_id = :id',
        {'id': s.id});
    expect(docs.single['clase'], 'ENTRADA');
    expect(docs.single['sha256'], sha256.convert(pdf).toString());
    expect(docs.single['contenido'], pdf);
    expect(docs.single['version'], 1);

    final seg = await bd.consultar(
        'SELECT accion, comentario, usuario_id FROM seguimientos WHERE solicitud_id = :id',
        {'id': s.id});
    expect(seg.single['accion'], 'RADICACION');
    expect(seg.single['comentario'], 'Radicado por Ana Gómez');
    expect(seg.single['usuario_id'], ana.id);

    final s2 = await servicio.radicar(datos(), ana);
    expect(s2.radicadoEntrada, 'RAD-$anio-0002');
  });

  test('tildes, ñ y emojis se guardan idénticos', () async {
    final s = await servicio.radicar(
        datos(remitente: 'Peña Núñez 😀', asunto: 'Solicitud de copia — registro civil'),
        ana);
    final f = await bd.consultar(
        'SELECT remitente_nombre, asunto FROM solicitudes WHERE id = :id', {'id': s.id});
    expect(f.single['remitente_nombre'], 'Peña Núñez 😀');
    expect(f.single['asunto'], 'Solicitud de copia — registro civil');
  });

  test('quita espacios al inicio y al final', () async {
    final s = await servicio.radicar(datos(remitente: '  Pedro  ', asunto: ' Asunto '), ana);
    expect(s.remitenteNombre, 'Pedro');
    expect(s.asunto, 'Asunto');
  });

  test('un PDF falso no radica nada', () async {
    await expectLater(
        servicio.radicar(datos(pdf: Uint8List.fromList(utf8.encode('hola'))), ana),
        errorValidacion('El archivo no es un PDF válido.'));
    await expectLater(servicio.radicar(datos(pdf: Uint8List(0)), ana),
        errorValidacion('El archivo no es un PDF válido.'));
    expect(await contar('solicitudes'), 0);
  });

  test('un fallo a mitad no deja nada ni gasta el consecutivo', () async {
    await expectLater(servicio.radicar(datos(tipo: 9999), ana), throwsA(anything));
    expect(await contar('solicitudes'), 0);
    expect(await contar('documentos'), 0);
    final s = await servicio.radicar(datos(), ana);
    expect(s.radicadoEntrada, endsWith('-0001'));
  });

  group('validaciones', () {
    test('remitente vacío', () async {
      await expectLater(servicio.radicar(datos(remitente: '   '), ana),
          errorValidacion('Escriba el nombre del remitente.'));
    });
    test('correo inválido', () async {
      await expectLater(servicio.radicar(datos(correo: 'pedro@'), ana),
          errorValidacion('El correo no es válido.'));
    });
    test('correo vacío se guarda como nulo', () async {
      final s = await servicio.radicar(datos(correo: '  '), ana);
      expect(s.remitenteCorreo, isNull);
    });
    test('asunto vacío', () async {
      await expectLater(servicio.radicar(datos(asunto: ''), ana),
          errorValidacion('Escriba el asunto.'));
    });
    test('plazo fuera de rango', () async {
      await expectLater(servicio.radicar(datos(plazo: 0), ana),
          errorValidacion('El plazo debe estar entre 1 y 90 días hábiles.'));
      await expectLater(servicio.radicar(datos(plazo: 91), ana),
          errorValidacion('El plazo debe estar entre 1 y 90 días hábiles.'));
    });
    test('textos más largos que su columna dan un mensaje claro', () async {
      await expectLater(servicio.radicar(datos(remitente: 'a' * 151), ana),
          errorValidacion('El nombre del remitente no puede superar 150 caracteres.'));
      await expectLater(
          servicio.radicar(datos(correo: '${'a' * 140}@example.com'), ana),
          errorValidacion('El correo no puede superar 150 caracteres.'));
      await expectLater(servicio.radicar(datos(telefono: '1' * 31), ana),
          errorValidacion('El teléfono no puede superar 30 caracteres.'));
      await expectLater(servicio.radicar(datos(asunto: 'a' * 501), ana),
          errorValidacion('El asunto no puede superar 500 caracteres.'));
      await expectLater(servicio.radicar(datos(anexos: 'a' * 256), ana),
          errorValidacion('Los anexos no pueden superar 255 caracteres.'));
      await expectLater(
          servicio.radicar(datos(nombrePdf: '${'a' * 252}.pdf'), ana),
          errorValidacion('El nombre del archivo no puede superar 255 caracteres.'));
      // En el límite exacto sí radica (ñ y tildes cuentan como 1).
      final s = await servicio.radicar(
          datos(remitente: 'ñ' * 150, telefono: '1' * 30, asunto: 'é' * 500), ana);
      expect(s.remitenteNombre, 'ñ' * 150);
    });
    test('folios', () async {
      await expectLater(servicio.radicar(datos(folios: 0), ana),
          errorValidacion('Los folios deben ser 1 o más.'));
    });
    test('extensión del PDF', () async {
      await expectLater(servicio.radicar(datos(nombrePdf: 'foto.jpg'), ana),
          errorValidacion('El archivo debe ser PDF.'));
    });
  });

  test('el calendario incluye los días no hábiles registrados', () async {
    await bd.ejecutar(
        "INSERT INTO dias_no_habiles (fecha, descripcion) VALUES ('2026-12-18', 'Cierre')");
    final c = await cargarCalendario(bd);
    expect(c.esHabil(DateTime(2026, 12, 18)), isFalse);
  });
}
