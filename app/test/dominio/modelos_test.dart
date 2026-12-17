import 'package:correspondencia/dominio/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('los enums van y vuelven de la base de datos', () {
    expect(Rol.desdeBd('ADMIN'), Rol.admin);
    expect(EstadoSolicitud.enTramite.bd, 'EN_TRAMITE');
    expect(EstadoSolicitud.desdeBd('CERRADO'), EstadoSolicitud.cerrado);
    expect(MedioIngreso.desdeBd('PRESENCIAL').etiqueta, 'Presencial');
    expect(MedioIngreso.fisico.etiqueta, 'Físico');
    expect(MedioEntrega.fisico.bd, 'FISICO');
    expect(ClaseDocumento.recibidoFisico.bd, 'RECIBIDO_FISICO');
    expect(AccionSeguimiento.desdeBd('ENVIO_ACUSE'), AccionSeguimiento.envioAcuse);
    expect(AccionSeguimiento.cierre.etiqueta, 'Cierre');
  });
  test('valor desconocido lanza error', () {
    expect(() => Rol.desdeBd('OTRO'), throwsArgumentError);
  });
}
