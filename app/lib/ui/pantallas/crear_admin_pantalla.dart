import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../../servicios/auth_servicio.dart';
import '../arranque.dart';
import '../widgets/tarjeta_centrada.dart';

/// Primer arranque: crea la cuenta del administrador.
class CrearAdminPantalla extends StatefulWidget {
  final VoidCallback alCrear;
  const CrearAdminPantalla({super.key, required this.alCrear});

  @override
  State<CrearAdminPantalla> createState() => _CrearAdminPantallaState();
}

class _CrearAdminPantallaState extends State<CrearAdminPantalla> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _usuario = TextEditingController(text: 'admin');
  final _contrasena = TextEditingController();
  final _confirmacion = TextEditingController();
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_nombre, _usuario, _contrasena, _confirmacion]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _crear() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await context.read<Servicios>().auth.crearAdminInicial(
          nombre: _nombre.text,
          usuario: _usuario.text,
          contrasena: _contrasena.text);
      widget.alCrear();
    } on ErrorValidacion catch (e) {
      setState(() => _error = e.mensaje);
    } catch (_) {
      setState(() => _error = 'No se pudo crear la cuenta. Intente de nuevo.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? requerido(String? v, String msg) =>
        (v == null || v.trim().isEmpty) ? msg : null;
    return TarjetaCentrada(
      titulo: 'Configuración inicial',
      subtitulo: 'Cree la cuenta del administrador. Guarde la contraseña en un '
          'lugar seguro: con ella se crean las cuentas del Secretario.',
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombre,
              autofocus: true,
              maxLength: 120,
              decoration: const InputDecoration(
                  labelText: 'Nombre completo', counterText: ''),
              validator: (v) => requerido(v, 'Escriba el nombre.'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _usuario,
              maxLength: 40,
              decoration:
                  const InputDecoration(labelText: 'Usuario', counterText: ''),
              validator: (v) => requerido(v, 'Escriba el usuario.'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contrasena,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Contraseña', helperText: 'Mínimo 8 caracteres'),
              validator: (v) => validarContrasenaNueva(v ?? ''),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmacion,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Confirmar contraseña'),
              validator: (v) => v != _contrasena.text
                  ? 'Las contraseñas no coinciden.'
                  : null,
              onFieldSubmitted: (_) => _crear(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _guardando ? null : _crear,
              child: const Text('Crear administrador'),
            ),
          ],
        ),
      ),
    );
  }
}
