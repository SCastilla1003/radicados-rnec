import 'package:bcrypt/bcrypt.dart';

import '../datos/base_datos.dart';
import '../dominio/modelos.dart';
import '../dominio/textos.dart';
import '../repositorios/actividad_repo.dart';
import '../repositorios/usuarios_repo.dart';

sealed class ResultadoLogin {
  const ResultadoLogin();
}

class LoginExitoso extends ResultadoLogin {
  final Usuario usuario;
  const LoginExitoso(this.usuario);
}

class LoginFallido extends ResultadoLogin {
  final String mensaje;
  const LoginFallido(this.mensaje);
}

const _msgIncorrecto = 'Usuario o contraseña incorrectos.';
const _msgBloqueado = 'Cuenta bloqueada por 15 minutos por intentos fallidos.';
const _intentosMaximos = 5;

/// Valida una contraseña nueva; devuelve el mensaje de error o `null`.
String? validarContrasenaNueva(String c) {
  if (c.length < 8) return 'La contraseña debe tener al menos 8 caracteres.';
  if (c.length > 72) return 'La contraseña no puede superar 72 caracteres.';
  return null;
}

class AuthServicio {
  final BaseDatos _bd;
  AuthServicio(this._bd);

  static String hashear(String contrasena) =>
      BCrypt.hashpw(contrasena, BCrypt.gensalt(logRounds: 10));

  Future<bool> existeAdmin() => UsuariosRepo(_bd).existeAdmin();

  Future<Usuario> crearAdminInicial({
    required String nombre,
    required String usuario,
    required String contrasena,
  }) async {
    final n = nombre.trim();
    final u = usuario.trim();
    if (n.isEmpty) throw const ErrorValidacion('Escriba el nombre.');
    if (u.isEmpty) throw const ErrorValidacion('Escriba el usuario.');
    final largo = superaLargo(n, 120, 'El nombre no puede superar 120 caracteres.') ??
        superaLargo(u, 40, 'El usuario no puede superar 40 caracteres.');
    if (largo != null) throw ErrorValidacion(largo);
    final error = validarContrasenaNueva(contrasena);
    if (error != null) throw ErrorValidacion(error);
    final hash = hashear(contrasena);
    return _bd.transaccion((tx) async {
      // Bloquea la tabla de usuarios para que dos arranques no creen dos admin.
      await tx.consultar('SELECT id FROM usuarios FOR UPDATE');
      final repo = UsuariosRepo(tx);
      if (await repo.existeAdmin()) {
        throw const ErrorValidacion('Ya existe un administrador.');
      }
      final id = await repo.insertar(
          nombre: n, usuario: u, hashContrasena: hash, rol: Rol.admin);
      return Usuario(id: id, nombre: n, usuario: u, rol: Rol.admin, activo: true);
    });
  }

  Future<ResultadoLogin> iniciarSesion(String usuario, String contrasena,
      {required String equipo}) async {
    final filas = await _bd.consultar(
      'SELECT id, nombre, usuario, hash_contrasena, rol, activo, '
      'intentos_fallidos, '
      '(bloqueado_hasta IS NOT NULL AND bloqueado_hasta > NOW()) AS bloqueado '
      'FROM usuarios WHERE usuario = :u',
      {'u': usuario.trim()},
    );
    Future<ResultadoLogin> fallo(int? id, String detalle, String msg) async {
      await registrarActividad(_bd,
          usuarioId: id, evento: 'LOGIN_FALLIDO', detalle: detalle, equipo: equipo);
      return LoginFallido(msg);
    }

    if (filas.isEmpty) {
      return fallo(null, 'Usuario inexistente: ${usuario.trim()}', _msgIncorrecto);
    }
    final f = filas.single;
    final id = f['id'] as int;
    if ((f['bloqueado'] as int) == 1) {
      return fallo(id, 'Cuenta bloqueada', _msgBloqueado);
    }
    if ((f['activo'] as int) != 1) {
      return fallo(id, 'Cuenta inactiva', _msgIncorrecto);
    }
    final correcta = contrasena.length <= 72 &&
        BCrypt.checkpw(contrasena, f['hash_contrasena'] as String);
    if (!correcta) {
      final intentos = (f['intentos_fallidos'] as int) + 1;
      if (intentos >= _intentosMaximos) {
        await _bd.ejecutar(
          'UPDATE usuarios SET intentos_fallidos = 0, '
          'bloqueado_hasta = NOW() + INTERVAL 15 MINUTE WHERE id = :id',
          {'id': id},
        );
      } else {
        await _bd.ejecutar(
          'UPDATE usuarios SET intentos_fallidos = :n WHERE id = :id',
          {'n': intentos, 'id': id},
        );
      }
      return fallo(id, 'Contraseña incorrecta', _msgIncorrecto);
    }
    await _bd.ejecutar(
      'UPDATE usuarios SET ultimo_ingreso = NOW(), intentos_fallidos = 0, '
      'bloqueado_hasta = NULL WHERE id = :id',
      {'id': id},
    );
    await registrarActividad(_bd, usuarioId: id, evento: 'LOGIN', equipo: equipo);
    return LoginExitoso(usuarioDesdeFila(f));
  }
}
