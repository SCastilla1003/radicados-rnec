import 'dart:typed_data';

import 'package:correspondencia/datos/base_datos.dart';
import 'package:correspondencia/datos/migraciones.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo_bd.dart';

Matcher errorMysql(String texto) =>
    throwsA(predicate((e) => e.toString().contains(texto), 'error "$texto"'));

/// Inserta un usuario, una solicitud EN_TRAMITE, un documento, un
/// seguimiento y una actividad. Devuelve el id de la solicitud.
Future<int> sembrar(BaseDatos bd) async {
  await bd.ejecutar("INSERT INTO usuarios (id, nombre, usuario, hash_contrasena, rol) "
      "VALUES (1, 'Ana', 'ana', 'x', 'SECRETARIO')");
  await bd.ejecutar("INSERT INTO solicitudes (id, radicado_entrada, fecha_ingreso, "
      "remitente_nombre, medio_ingreso, tipo_solicitud_id, asunto, "
      "plazo_dias_habiles, fecha_limite, creado_por) VALUES (1, 'RAD-2026-0001', "
      "NOW(), 'Pedro', 'FISICO', 1, 'Asunto', 15, '2027-01-12', 1)");
  await bd.ejecutar(
      "INSERT INTO documentos (solicitud_id, clase, nombre_archivo, tamano_bytes, "
      "sha256, contenido, subido_por) VALUES (1, 'ENTRADA', 'a.pdf', 3, "
      "REPEAT('0', 64), :c, 1)",
      {'c': Uint8List.fromList([1, 2, 3])});
  await bd.ejecutar("INSERT INTO seguimientos (solicitud_id, usuario_id, accion, "
      "comentario) VALUES (1, 1, 'RADICACION', 'Radicado por Ana')");
  await bd.ejecutar("INSERT INTO actividad (usuario_id, evento, detalle, equipo) "
      "VALUES (1, 'LOGIN', '', 'PC1')");
  return 1;
}

void main() {
  late BaseDatos bd;
  setUp(() async => bd = await abrirBdLimpia());
  tearDown(() => bd.cerrar());

  test('aplica la versión 1 y es idempotente', () async {
    expect(await aplicarMigraciones(bd), 1);
    expect(await aplicarMigraciones(bd), 1);
    final v = await bd.consultar(
        "SELECT valor FROM configuracion WHERE clave = 'version_esquema'");
    expect(v.single['valor'], '1');
  });

  test('tipos de solicitud iniciales', () async {
    await aplicarMigraciones(bd);
    final filas = await bd.consultar(
        'SELECT nombre, plazo_dias_habiles FROM tipos_solicitud ORDER BY id');
    expect(filas.map((f) => '${f['nombre']} ${f['plazo_dias_habiles']}').toList(), [
      'Petición general 15',
      'Petición de documentos o información 10',
      'Consulta 30',
      'Queja 15',
      'Reclamo 15',
      'Sugerencia 15',
      'Denuncia 15',
      'Otro 15',
    ]);
  });

  group('inmutabilidad', () {
    setUp(() async {
      await aplicarMigraciones(bd);
      await sembrar(bd);
    });

    test('la bitácora no se modifica ni se borra', () async {
      expect(bd.ejecutar("UPDATE seguimientos SET comentario = 'x'"),
          errorMysql('La bitácora no se puede modificar'));
      expect(bd.ejecutar('DELETE FROM seguimientos'),
          errorMysql('La bitácora no se puede modificar'));
    });

    test('los documentos no se modifican ni se borran', () async {
      expect(bd.ejecutar("UPDATE documentos SET nombre_archivo = 'x'"),
          errorMysql('Los documentos no se pueden modificar'));
      expect(bd.ejecutar('DELETE FROM documentos'),
          errorMysql('Los documentos no se pueden modificar'));
    });

    test('la actividad no se modifica ni se borra', () async {
      expect(bd.ejecutar("UPDATE actividad SET detalle = 'x'"),
          errorMysql('El registro de actividad no se puede modificar'));
      expect(bd.ejecutar('DELETE FROM actividad'),
          errorMysql('El registro de actividad no se puede modificar'));
    });

    test('las solicitudes no se borran', () async {
      expect(bd.ejecutar('DELETE FROM solicitudes'),
          errorMysql('Las solicitudes no se pueden borrar'));
    });

    test('una solicitud cerrada no se modifica', () async {
      await bd.ejecutar(
          "UPDATE solicitudes SET estado = 'CERRADO', fecha_cierre = NOW()");
      expect(bd.ejecutar("UPDATE solicitudes SET asunto = 'otro'"),
          errorMysql('El caso está cerrado y no se puede modificar'));
    });

    test('con permiso explícito sí se modifica la cerrada', () async {
      await bd.ejecutar(
          "UPDATE solicitudes SET estado = 'CERRADO', fecha_cierre = NOW()");
      await bd.transaccion((tx) async {
        await tx.ejecutar('SET @permitir_cambio_cerrado = 1');
        await tx.ejecutar("UPDATE solicitudes SET asunto = 'corregido'");
        await tx.ejecutar('SET @permitir_cambio_cerrado = 0');
      });
      final f = await bd.consultar('SELECT asunto FROM solicitudes');
      expect(f.single['asunto'], 'corregido');
    });

    test('no se agregan notas a una solicitud cerrada', () async {
      await bd.ejecutar(
          "UPDATE solicitudes SET estado = 'CERRADO', fecha_cierre = NOW()");
      expect(
          bd.ejecutar("INSERT INTO seguimientos (solicitud_id, usuario_id, "
              "accion, comentario) VALUES (1, 1, 'NOTA', 'hola')"),
          errorMysql('El caso está cerrado'));
    });
  });
}
