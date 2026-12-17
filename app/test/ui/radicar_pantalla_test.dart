import 'dart:typed_data';

import 'package:correspondencia/ui/pantallas/radicar_pantalla.dart';
import 'package:correspondencia/ui/sesion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../integracion/apoyo_bd.dart';
import 'apoyo_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_CO'));

  testWidgets('valida, rechaza un archivo que no es PDF y radica', (t) async {
    final s = await serviciosDePrueba(t);
    final ana = (await t.runAsync(() => crearSecretarioPrueba(s.bd)))!;
    var archivo = (nombre: 'foto.jpg', bytes: Uint8List.fromList([1, 2, 3]));
    await montar(t, s, Sesion()..iniciar(ana),
        RadicarPantalla(elegirPdf: () async => archivo));
    await esperarBd(t, () => false); // carga tipos y calendario

    await t.tap(find.text('Radicar'));
    await t.pump();
    expect(find.text('Escriba el nombre del remitente.'), findsOneWidget);
    expect(find.text('Elija el tipo de solicitud.'), findsOneWidget);
    expect(find.text('Escriba el asunto.'), findsOneWidget);
    expect(find.text('Adjunte el PDF de la solicitud.'), findsOneWidget);

    await t.enterText(find.bySemanticsLabel('Nombre del remitente *'), 'Peña Núñez');
    await t.enterText(find.bySemanticsLabel('Correo'), 'pena@example.com');
    await t.enterText(find.bySemanticsLabel('Asunto *'), 'Copia de registro civil');
    await t.tap(find.byType(DropdownButtonFormField<int>));
    await t.pumpAndSettle();
    await t.tap(find.text('Queja').last);
    await t.pumpAndSettle();
    // Al elegir el tipo se llena el plazo y desaparece su error.
    expect(find.text('El plazo debe estar entre 1 y 90 días hábiles.'), findsNothing);
    expect(find.textContaining('Fecha límite:'), findsOneWidget);

    await t.ensureVisible(find.text('Elegir PDF'));
    await t.pump();
    await t.tap(find.text('Elegir PDF'));
    await t.pump();
    expect(find.text('El archivo debe ser PDF.'), findsOneWidget);

    archivo = (nombre: 'solicitud.pdf', bytes: pdfPrueba());
    await t.tap(find.text('Elegir PDF'));
    await t.pump();
    expect(find.textContaining('solicitud.pdf'), findsOneWidget);

    expect(find.text('Elija el tipo de solicitud.'), findsNothing);
    await t.ensureVisible(find.text('Radicar'));
    await t.pump();
    await t.tap(find.text('Radicar'));
    await esperarBd(t, () => hay(find.textContaining('Radicado RAD-')));
    expect(find.textContaining('Radicado RAD-'), findsOneWidget);
    final filas = (await t.runAsync(() => s.bd.consultar(
        'SELECT remitente_nombre, plazo_dias_habiles FROM solicitudes')))!;
    expect(filas.single['remitente_nombre'], 'Peña Núñez');
    expect(filas.single['plazo_dias_habiles'], 15);
    await t.runAsync(s.bd.cerrar);
  });
}
