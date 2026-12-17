import '../datos/base_datos.dart';
import '../dominio/modelos.dart';

class UsuariosRepo {
  final Ejecutor _e;
  UsuariosRepo(this._e);

  Future<int> insertar({
    required String nombre,
    required String usuario,
    required String hashContrasena,
    required Rol rol,
  }) async {
    await _e.ejecutar(
      'INSERT INTO usuarios (nombre, usuario, hash_contrasena, rol) '
      'VALUES (:nombre, :usuario, :hash, :rol)',
      {'nombre': nombre, 'usuario': usuario, 'hash': hashContrasena, 'rol': rol.bd},
    );
    final f = await _e.consultar(
        'SELECT id FROM usuarios WHERE usuario = :u', {'u': usuario});
    return f.single['id'] as int;
  }

  Future<bool> existeAdmin() async {
    final f = await _e.consultar(
        "SELECT COUNT(*) AS n FROM usuarios WHERE rol = 'ADMIN'");
    return (f.single['n'] as int) > 0;
  }
}

Usuario usuarioDesdeFila(Map<String, dynamic> f) => Usuario(
      id: f['id'] as int,
      nombre: f['nombre'] as String,
      usuario: f['usuario'] as String,
      rol: Rol.desdeBd(f['rol'] as String),
      activo: (f['activo'] as int) == 1,
    );
