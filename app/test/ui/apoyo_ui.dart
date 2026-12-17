import 'package:correspondencia/ui/arranque.dart';
import 'package:correspondencia/ui/sesion.dart';
import 'package:correspondencia/ui/tema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../integracion/apoyo_bd.dart';

/// Servicios reales sobre la base de prueba (se crea limpia).
///
/// Abre de una vez todas las conexiones del pool fuera del reloj simulado de
/// las pruebas: una conexión nueva abierta bajo ese reloj se queda esperando.
Future<Servicios> serviciosDePrueba(WidgetTester t) async =>
    (await t.runAsync(() async {
      final bd = await bdDePruebaMigrada();
      await Future.wait([
        for (var i = 0; i < 5; i++) bd.consultar('SELECT SLEEP(0.05)'),
      ]);
      return Servicios(bd, equipo: 'PC-PRUEBA');
    }))!;

/// Monta [pantalla] con los providers y el tema del programa.
Future<void> montar(WidgetTester t, Servicios s, Sesion sesion, Widget pantalla) async {
  t.view.physicalSize = const Size(1280, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MultiProvider(
    providers: [
      Provider<Servicios>.value(value: s),
      ChangeNotifierProvider<Sesion>.value(value: sesion),
    ],
    child: MaterialApp(theme: temaInstitucional(), home: pantalla),
  ));
}

/// Deja correr la E/S real (MySQL) y redibuja hasta que [condicion] se
/// cumpla (o hasta ~8 s).
Future<void> esperarBd(WidgetTester t, [bool Function()? condicion]) async {
  for (var i = 0; i < 80; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
    if (condicion != null && condicion()) return;
  }
}

bool hay(Finder f) => f.evaluate().isNotEmpty;
