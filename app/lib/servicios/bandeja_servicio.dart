import '../datos/base_datos.dart';
import '../dominio/modelos.dart';
import '../dominio/semaforo.dart';
import '../repositorios/calendario_repo.dart';
import '../repositorios/solicitudes_repo.dart';
import 'radicacion_servicio.dart';

export '../repositorios/solicitudes_repo.dart' show FiltroBandeja;

enum FiltroRapido {
  todos('Todos'),
  enTramite('En trámite'),
  porVencer('Por vencer'),
  vencidos('Vencidos'),
  cerrados('Cerrados');

  final String etiqueta;
  const FiltroRapido(this.etiqueta);
}

class ItemBandeja {
  final ResumenSolicitud resumen;
  final ColorSemaforo semaforo;
  const ItemBandeja(this.resumen, this.semaforo);
}

class Bandeja {
  final List<ItemBandeja> items;

  /// Casos en trámite en amarillo, sin importar el filtro aplicado.
  final int porVencer;

  /// Casos en trámite en rojo, sin importar el filtro aplicado.
  final int vencidas;

  const Bandeja(this.items, {required this.porVencer, required this.vencidas});
}

const largoMaximoNota = 2000;

class BandejaServicio {
  final BaseDatos _bd;
  BandejaServicio(this._bd);

  Future<Bandeja> cargar(FiltroRapido rapido, FiltroBandeja f,
      {DateTime? hoy}) async {
    final fechaHoy = hoy ??
        (await _bd.consultar('SELECT NOW() AS ahora')).single['ahora']
            as DateTime;
    final calendario = await cargarCalendario(_bd);
    final repo = SolicitudesRepo(_bd);

    ItemBandeja item(ResumenSolicitud r) => ItemBandeja(
        r,
        calcularSemaforo(
          hoy: fechaHoy,
          fechaLimite: r.fechaLimite,
          cerrado: r.estado == EstadoSolicitud.cerrado,
          calendario: calendario,
        ));

    final filtrados = (await repo.listar(f)).map(item).toList();
    // Los contadores siempre cuentan todos los casos en trámite.
    final todos =
        f.vacio ? filtrados : (await repo.listar(const FiltroBandeja())).map(item);
    final porVencer =
        todos.where((i) => i.semaforo == ColorSemaforo.amarillo).length;
    final vencidas = todos.where((i) => i.semaforo == ColorSemaforo.rojo).length;

    bool pasa(ItemBandeja i) => switch (rapido) {
          FiltroRapido.todos => true,
          FiltroRapido.enTramite => i.resumen.estado == EstadoSolicitud.enTramite,
          FiltroRapido.porVencer => i.semaforo == ColorSemaforo.amarillo,
          FiltroRapido.vencidos => i.semaforo == ColorSemaforo.rojo,
          FiltroRapido.cerrados => i.resumen.estado == EstadoSolicitud.cerrado,
        };

    return Bandeja(filtrados.where(pasa).toList(),
        porVencer: porVencer, vencidas: vencidas);
  }

  Future<void> agregarNota(int solicitudId, String texto, Usuario quien) async {
    final nota = texto.trim();
    if (nota.isEmpty) throw const ErrorValidacion('Escriba la nota.');
    if (nota.length > largoMaximoNota) {
      throw const ErrorValidacion('La nota no puede superar 2000 caracteres.');
    }
    await _bd.transaccion((tx) async {
      final filas = await tx.consultar(
          'SELECT estado FROM solicitudes WHERE id = :id FOR UPDATE',
          {'id': solicitudId});
      if (filas.isEmpty) throw const ErrorValidacion('La solicitud no existe.');
      if (filas.single['estado'] == EstadoSolicitud.cerrado.bd) {
        throw const ErrorValidacion('El caso está cerrado.');
      }
      await insertarSeguimiento(tx,
          solicitudId: solicitudId,
          quien: quien,
          accion: AccionSeguimiento.nota,
          comentario: nota);
    });
  }
}
