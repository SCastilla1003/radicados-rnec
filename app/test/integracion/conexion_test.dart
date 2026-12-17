import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'apoyo_bd.dart';

void main() {
  test('ida y vuelta de 10 MB binarios', () async {
    final bd = await abrirBdLimpia();
    addTearDown(bd.cerrar);
    await bd.ejecutar('CREATE TABLE p (id INT PRIMARY KEY, datos LONGBLOB)');
    final datos =
        Uint8List.fromList(List.generate(10 * 1024 * 1024, (i) => i % 256));
    await bd.ejecutar(
        'INSERT INTO p VALUES (:id, :datos)', {'id': 1, 'datos': datos});
    final filas = await bd.consultar('SELECT datos FROM p WHERE id = 1');
    expect(filas.single['datos'], datos);
  });

  test('texto utf8mb4 intacto y tipos convertidos', () async {
    final bd = await abrirBdLimpia();
    addTearDown(bd.cerrar);
    await bd.ejecutar('CREATE TABLE t (id INT PRIMARY KEY, nombre VARCHAR(50), '
        'f DATETIME, d DATE, n INT NULL)');
    await bd.ejecutar('INSERT INTO t VALUES (:id, :nombre, :f, :d, :n)', {
      'id': 7,
      'nombre': 'Peña Núñez 😀',
      'f': DateTime(2026, 12, 17, 10, 30, 5),
      'd': DateTime(2027, 1, 12),
      'n': null,
    });
    final fila = (await bd.consultar('SELECT * FROM t WHERE id = :id', {'id': 7}))
        .single;
    expect(fila['id'], 7);
    expect(fila['nombre'], 'Peña Núñez 😀');
    expect(fila['f'], DateTime(2026, 12, 17, 10, 30, 5));
    expect(fila['d'], DateTime(2027, 1, 12));
    expect(fila['n'], isNull);
  });

  test('ejecutar devuelve filas afectadas', () async {
    final bd = await abrirBdLimpia();
    addTearDown(bd.cerrar);
    await bd.ejecutar('CREATE TABLE c (id INT PRIMARY KEY)');
    expect(await bd.ejecutar('INSERT INTO c VALUES (1), (2), (3)'), 3);
    expect(await bd.ejecutar('DELETE FROM c WHERE id > :x', {'x': 1}), 2);
  });

  test('transacción con error no deja cambios', () async {
    final bd = await abrirBdLimpia();
    addTearDown(bd.cerrar);
    await bd.ejecutar('CREATE TABLE c (id INT PRIMARY KEY)');
    await expectLater(
      bd.transaccion((tx) async {
        await tx.ejecutar('INSERT INTO c VALUES (:id)', {'id': 1});
        throw StateError('falla a propósito');
      }),
      throwsStateError,
    );
    final filas = await bd.consultar('SELECT COUNT(*) AS n FROM c');
    expect(filas.single['n'], 0);
  });

  test('TEXT llega como texto', () async {
    final bd = await abrirBdLimpia();
    addTearDown(bd.cerrar);
    await bd.ejecutar('CREATE TABLE x (id INT PRIMARY KEY, c TEXT)');
    await bd.ejecutar('INSERT INTO x VALUES (1, :c)', {'c': 'Nota con ñ'});
    final fila = (await bd.consultar('SELECT c FROM x')).single;
    expect(fila['c'], 'Nota con ñ');
  });
}
