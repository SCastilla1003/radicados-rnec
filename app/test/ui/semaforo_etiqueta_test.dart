import 'package:correspondencia/dominio/semaforo.dart';
import 'package:correspondencia/ui/widgets/semaforo_etiqueta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('muestra el color con su etiqueta de texto', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(body: SemaforoEtiqueta(ColorSemaforo.amarillo))));
    expect(find.text('Por vencer'), findsOneWidget);
  });
  testWidgets('modo compacto también deja la etiqueta como tooltip', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SemaforoEtiqueta(ColorSemaforo.rojo, compacto: true))));
    expect(find.byTooltip('Vencido'), findsOneWidget);
  });
}
