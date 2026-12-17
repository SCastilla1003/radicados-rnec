import 'package:correspondencia/ui/pantallas/login_pantalla.dart';
import 'package:correspondencia/ui/sesion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'apoyo_ui.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_CO'));

  testWidgets('contraseña mala muestra el error y la buena inicia sesión',
      (t) async {
    final s = await serviciosDePrueba(t);
    await t.runAsync(() => s.auth.crearAdminInicial(
        nombre: 'Santiago', usuario: 'admin', contrasena: 'clave-segura'));
    final sesion = Sesion();
    await montar(t, s, sesion, const LoginPantalla());

    await t.enterText(find.bySemanticsLabel('Usuario'), 'admin');
    await t.enterText(find.bySemanticsLabel('Contraseña'), 'mala');
    await t.tap(find.text('Iniciar sesión').last);
    await esperarBd(t, () => hay(find.text('Usuario o contraseña incorrectos.')));
    expect(find.text('Usuario o contraseña incorrectos.'), findsOneWidget);
    expect(sesion.usuario, isNull);

    await t.enterText(find.bySemanticsLabel('Contraseña'), 'clave-segura');
    await t.tap(find.text('Iniciar sesión').last);
    await esperarBd(t, () => sesion.usuario != null);
    expect(sesion.usuario?.nombre, 'Santiago');
    await t.runAsync(s.bd.cerrar);
  });

  testWidgets('campos vacíos piden completar', (t) async {
    final s = await serviciosDePrueba(t);
    await montar(t, s, Sesion(), const LoginPantalla());
    await t.tap(find.text('Iniciar sesión').last);
    await t.pump();
    expect(find.text('Escriba el usuario y la contraseña.'), findsOneWidget);
    await t.runAsync(s.bd.cerrar);
  });
}
