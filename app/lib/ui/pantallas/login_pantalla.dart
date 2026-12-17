import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../servicios/auth_servicio.dart';
import '../arranque.dart';
import '../sesion.dart';
import '../widgets/tarjeta_centrada.dart';

class LoginPantalla extends StatefulWidget {
  const LoginPantalla({super.key});

  @override
  State<LoginPantalla> createState() => _LoginPantallaState();
}

class _LoginPantallaState extends State<LoginPantalla> {
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  bool _entrando = false;
  String? _error;

  @override
  void dispose() {
    _usuario.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_entrando) return;
    if (_usuario.text.trim().isEmpty || _contrasena.text.isEmpty) {
      setState(() => _error = 'Escriba el usuario y la contraseña.');
      return;
    }
    setState(() {
      _entrando = true;
      _error = null;
    });
    final servicios = context.read<Servicios>();
    final sesion = context.read<Sesion>();
    try {
      final r = await servicios.auth.iniciarSesion(
          _usuario.text, _contrasena.text,
          equipo: servicios.equipo);
      if (!mounted) return;
      switch (r) {
        case LoginExitoso(:final usuario):
          sesion.iniciar(usuario);
        case LoginFallido(:final mensaje):
          setState(() {
            _error = mensaje;
            _contrasena.clear();
          });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudo iniciar sesión. Verifique la conexión e intente de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _entrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TarjetaCentrada(
      titulo: 'Iniciar sesión',
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _usuario,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Usuario'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contrasena,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña'),
              onSubmitted: (_) => _entrar(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _entrando ? null : _entrar,
              child: _entrando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Iniciar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}
