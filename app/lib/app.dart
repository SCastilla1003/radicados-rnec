import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'ui/arranque.dart';
import 'ui/pantallas/bandeja_pantalla.dart';
import 'ui/pantallas/crear_admin_pantalla.dart';
import 'ui/pantallas/error_conexion_pantalla.dart';
import 'ui/pantallas/login_pantalla.dart';
import 'ui/sesion.dart';
import 'ui/tema.dart';

class CorrespondenciaApp extends StatefulWidget {
  const CorrespondenciaApp({super.key});

  @override
  State<CorrespondenciaApp> createState() => _CorrespondenciaAppState();
}

class _CorrespondenciaAppState extends State<CorrespondenciaApp> {
  late Future<Servicios> _servicios = iniciarServicios();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Servicios>(
      future: _servicios,
      builder: (context, snap) {
        if (snap.hasData) {
          return MultiProvider(
            providers: [
              Provider<Servicios>.value(value: snap.data!),
              ChangeNotifierProvider(create: (_) => Sesion()),
            ],
            child: _app(const _Puerta()),
          );
        }
        if (snap.hasError) {
          return _app(ErrorConexionPantalla(
            error: snap.error!,
            alReintentar: () =>
                setState(() => _servicios = iniciarServicios()),
          ));
        }
        return _app(const Scaffold(
            body: Center(child: CircularProgressIndicator())));
      },
    );
  }

  Widget _app(Widget home) => MaterialApp(
        title: 'Control de Correspondencia',
        debugShowCheckedModeBanner: false,
        theme: temaInstitucional(),
        locale: const Locale('es', 'CO'),
        home: home,
      );
}

/// Decide qué mostrar: configuración inicial, inicio de sesión o bandeja.
class _Puerta extends StatefulWidget {
  const _Puerta();

  @override
  State<_Puerta> createState() => _PuertaState();
}

class _PuertaState extends State<_Puerta> {
  late Future<bool> _hayAdmin = context.read<Servicios>().auth.existeAdmin();

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<Sesion>().usuario;
    if (usuario != null) return const BandejaPantalla();
    return FutureBuilder<bool>(
      future: _hayAdmin,
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorConexionPantalla(
            error: snap.error!,
            alReintentar: () => setState(() =>
                _hayAdmin = context.read<Servicios>().auth.existeAdmin()),
          );
        }
        if (!snap.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (!snap.data!) {
          return CrearAdminPantalla(
              alCrear: () => setState(() => _hayAdmin = Future.value(true)));
        }
        return const LoginPantalla();
      },
    );
  }
}
