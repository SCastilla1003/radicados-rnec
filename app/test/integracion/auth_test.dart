import 'package:correspondencia/datos/base_datos.dart';
import 'package:correspondencia/dominio/modelos.dart';
import 'package:correspondencia/repositorios/usuarios_repo.dart';
import 'package:correspondencia/servicios/auth_servicio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo_bd.dart';

void main() {
  late BaseDatos bd;
  late AuthServicio auth;
  setUp(() async {
    bd = await bdDePruebaMigrada();
    auth = AuthServicio(bd);
  });
  tearDown(() => bd.cerrar());

  Future<Usuario> crearAdmin() => auth.crearAdminInicial(
      nombre: 'Santiago', usuario: 'admin', contrasena: 'clave-segura');

  Future<ResultadoLogin> entrar(String u, String c) =>
      auth.iniciarSesion(u, c, equipo: 'PC-PRUEBA');

  test('crea el admin inicial una sola vez', () async {
    expect(await auth.existeAdmin(), isFalse);
    final u = await crearAdmin();
    expect(u.rol, Rol.admin);
    expect(await auth.existeAdmin(), isTrue);
    await expectLater(crearAdmin(), throwsA(isA<ErrorValidacion>()
        .having((e) => e.mensaje, 'mensaje', 'Ya existe un administrador.')));
  });

  test('valida la longitud de la contraseña', () async {
    await expectLater(
        auth.crearAdminInicial(nombre: 'S', usuario: 'admin', contrasena: '1234567'),
        throwsA(isA<ErrorValidacion>().having((e) => e.mensaje, 'mensaje',
            'La contraseña debe tener al menos 8 caracteres.')));
    await expectLater(
        auth.crearAdminInicial(nombre: 'S', usuario: 'admin', contrasena: 'a' * 73),
        throwsA(isA<ErrorValidacion>().having((e) => e.mensaje, 'mensaje',
            'La contraseña no puede superar 72 caracteres.')));
  });

  test('nombre y usuario más largos que su columna dan un mensaje claro', () async {
    await expectLater(
        auth.crearAdminInicial(nombre: 'a' * 121, usuario: 'admin', contrasena: 'clave-segura'),
        throwsA(isA<ErrorValidacion>().having((e) => e.mensaje, 'mensaje',
            'El nombre no puede superar 120 caracteres.')));
    await expectLater(
        auth.crearAdminInicial(nombre: 'S', usuario: 'a' * 41, contrasena: 'clave-segura'),
        throwsA(isA<ErrorValidacion>().having((e) => e.mensaje, 'mensaje',
            'El usuario no puede superar 40 caracteres.')));
  });

  test('un usuario larguísimo al iniciar sesión no rompe el registro', () async {
    await crearAdmin();
    expect(await entrar('x' * 600, 'lo-que-sea'), isA<LoginFallido>());
  });

  test('guarda la contraseña con hash bcrypt', () async {
    await crearAdmin();
    final f = await bd.consultar('SELECT hash_contrasena FROM usuarios');
    final hash = f.single['hash_contrasena'] as String;
    expect(hash, isNot('clave-segura'));
    expect(hash, startsWith(r'$2'));
  });

  test('inicio de sesión correcto', () async {
    await crearAdmin();
    final r = await entrar('admin', 'clave-segura');
    expect(r, isA<LoginExitoso>());
    expect((r as LoginExitoso).usuario.rol, Rol.admin);
    final f = await bd.consultar(
        "SELECT ultimo_ingreso, intentos_fallidos FROM usuarios WHERE usuario = 'admin'");
    expect(f.single['ultimo_ingreso'], isNotNull);
    expect(f.single['intentos_fallidos'], 0);
  });

  test('mensaje genérico para contraseña mala, usuario inexistente o inactivo', () async {
    await crearAdmin();
    const msg = 'Usuario o contraseña incorrectos.';
    expect((await entrar('admin', 'mala') as LoginFallido).mensaje, msg);
    expect((await entrar('nadie', 'clave-segura') as LoginFallido).mensaje, msg);
    await UsuariosRepo(bd).insertar(
        nombre: 'Ana',
        usuario: 'ana',
        hashContrasena: AuthServicio.hashear('otra-clave'),
        rol: Rol.secretario);
    await bd.ejecutar("UPDATE usuarios SET activo = 0 WHERE usuario = 'ana'");
    expect((await entrar('ana', 'otra-clave') as LoginFallido).mensaje, msg);
  });

  test('bloqueo tras 5 intentos fallidos y desbloqueo al vencer', () async {
    await crearAdmin();
    for (var i = 0; i < 5; i++) {
      await entrar('admin', 'mala');
    }
    final r = await entrar('admin', 'clave-segura');
    expect((r as LoginFallido).mensaje,
        'Cuenta bloqueada por 15 minutos por intentos fallidos.');
    await bd.ejecutar(
        'UPDATE usuarios SET bloqueado_hasta = NOW() - INTERVAL 1 MINUTE');
    expect(await entrar('admin', 'clave-segura'), isA<LoginExitoso>());
    final f = await bd.consultar('SELECT intentos_fallidos FROM usuarios');
    expect(f.single['intentos_fallidos'], 0);
  });

  test('registra la actividad de inicio de sesión', () async {
    await crearAdmin();
    await entrar('admin', 'clave-segura');
    await entrar('admin', 'mala');
    final f = await bd.consultar(
        'SELECT evento, equipo FROM actividad ORDER BY id');
    expect(f.map((e) => e['evento']).toList(), ['LOGIN', 'LOGIN_FALLIDO']);
    expect(f.every((e) => e['equipo'] == 'PC-PRUEBA'), isTrue);
  });
}
