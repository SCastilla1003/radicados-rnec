import 'package:correspondencia/dominio/modelos.dart';
import 'package:correspondencia/servicios/radicacion_servicio.dart';
import 'package:correspondencia/ui/pantallas/detalle_pantalla.dart';
import 'package:correspondencia/ui/sesion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../integracion/apoyo_bd.dart';
import 'apoyo_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_CO'));

  testWidgets('muestra el caso, agrega una nota y lo cierra', (t) async {
    final s = await serviciosDePrueba(t);
    final ana = (await t.runAsync(() => crearSecretarioPrueba(s.bd)))!;
    final sol = (await t.runAsync(() => s.radicacion.radicar(
        DatosRadicacion(
            remitenteNombre: 'Carla Ruiz',
            remitenteCorreo: 'carla@example.com',
            medioIngreso: MedioIngreso.presencial,
            tipoSolicitudId: 1,
            asunto: 'Copia de registro civil',
            plazoDiasHabiles: 15,
            nombreArchivoPdf: 'entrada.pdf',
            bytesPdf: pdfPrueba()),
        ana)))!;

    await montar(t, s, Sesion()..iniciar(ana),
        DetallePantalla(sol.id,
            elegirPdf: () async => (nombre: 'r.pdf', bytes: pdfPrueba())));
    await esperarBd(t, () => hay(find.text('Carla Ruiz')));
    expect(find.text('Caso ${sol.radicadoEntrada}'), findsOneWidget);
    expect(find.text('carla@example.com'), findsOneWidget);
    expect(find.textContaining('entrada.pdf'), findsOneWidget);
    expect(find.text('Radicado por Ana Gómez'), findsOneWidget);

    await t.enterText(find.bySemanticsLabel('Agregar nota'), 'Se pidió el libro al archivo.');
    await t.ensureVisible(find.text('Guardar nota'));
    await t.tap(find.text('Guardar nota'));
    await esperarBd(t, () => hay(find.text('Se pidió el libro al archivo.')));
    expect(find.text('Se pidió el libro al archivo.'), findsOneWidget);

    await t.tap(find.text('Responder y cerrar'));
    await t.pumpAndSettle();
    await esperarBd(t, () => hay(find.text('Responder y cerrar ${sol.radicadoEntrada}')));
    await t.tap(find.text('Cerrar caso'));
    await t.pump();
    expect(find.text('Adjunte el PDF de la respuesta.'), findsOneWidget);
    expect(find.text('Adjunte el PDF del recibido firmado.'), findsOneWidget);

    await t.tap(find.text('Elegir PDF').first);
    await t.pump();
    await t.ensureVisible(find.text('Elegir PDF'));
    await t.tap(find.text('Elegir PDF'));
    await t.pump();
    await t.ensureVisible(find.text('Cerrar caso'));
    await t.tap(find.text('Cerrar caso'));
    await t.pumpAndSettle();
    expect(find.textContaining('no se podrá modificar'), findsOneWidget);
    await t.tap(find.text('Cerrar caso').last);
    await esperarBd(t, () => hay(find.textContaining('Caso cerrado el')));

    expect(find.textContaining('Caso cerrado el'), findsOneWidget);
    expect(find.textContaining('Salida: SAL-'), findsOneWidget);
    expect(find.text('Responder y cerrar'), findsNothing);
    expect(find.text('Agregar nota'), findsNothing);
    await t.runAsync(s.bd.cerrar);
  });
}
