import 'package:correspondencia/dominio/modelos.dart';
import 'package:correspondencia/servicios/radicacion_servicio.dart';
import 'package:correspondencia/ui/pantallas/bandeja_pantalla.dart';
import 'package:correspondencia/ui/sesion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../integracion/apoyo_bd.dart';
import 'apoyo_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_CO'));

  testWidgets('lista, busca, filtra y avisa', (t) async {
    final s = await serviciosDePrueba(t);
    final ana = (await t.runAsync(() => crearSecretarioPrueba(s.bd)))!;
    Future<Solicitud> radicar(String remitente, String asunto) =>
        s.radicacion.radicar(
            DatosRadicacion(
                remitenteNombre: remitente,
                medioIngreso: MedioIngreso.presencial,
                tipoSolicitudId: 1,
                asunto: asunto,
                plazoDiasHabiles: 15,
                nombreArchivoPdf: 'a.pdf',
                bytesPdf: pdfPrueba()),
            ana);
    final a = (await t.runAsync(() => radicar('Ana Pérez', 'Copia registro')))!;
    final b = (await t.runAsync(() => radicar('Bruno Díaz', 'Certificado')))!;
    // B vence mañana o antes: queda "por vencer" o "vencida".
    await t.runAsync(() => s.bd.ejecutar(
        'UPDATE solicitudes SET fecha_limite = CURDATE() WHERE id = :id',
        {'id': b.id}));

    final sesion = Sesion()..iniciar(ana);
    await montar(t, s, sesion, const BandejaPantalla());
    await esperarBd(t, () => hay(find.text(a.radicadoEntrada)));

    expect(find.text(a.radicadoEntrada), findsOneWidget);
    expect(find.text(b.radicadoEntrada), findsOneWidget);
    expect(find.text('1 por vencer'), findsOneWidget);
    expect(find.text('Ana Gómez · Secretario'), findsOneWidget);

    await t.enterText(find.bySemanticsLabel('Buscar'), 'bruno');
    await t.pump(const Duration(milliseconds: 350));
    await esperarBd(t, () => !hay(find.text(a.radicadoEntrada)));
    expect(find.text(a.radicadoEntrada), findsNothing);
    expect(find.text(b.radicadoEntrada), findsOneWidget);

    await t.tap(find.text('Cerrados'));
    await esperarBd(t, () => hay(find.text('No hay solicitudes con este filtro.')));
    expect(find.text('No hay solicitudes con este filtro.'), findsOneWidget);

    await t.tap(find.text('Limpiar filtros'));
    await esperarBd(t, () => hay(find.text(a.radicadoEntrada)));
    expect(find.text(a.radicadoEntrada), findsOneWidget);
    await t.runAsync(s.bd.cerrar);
  });
}
