import 'package:material_ui/material_ui.dart';

import '../../dominio/modelos.dart';
import '../formato.dart';
import '../tema.dart';

IconData _icono(AccionSeguimiento a) => switch (a) {
      AccionSeguimiento.radicacion => Icons.move_to_inbox_outlined,
      AccionSeguimiento.envioAcuse => Icons.mark_email_read_outlined,
      AccionSeguimiento.nota => Icons.sticky_note_2_outlined,
      AccionSeguimiento.correccion => Icons.edit_outlined,
      AccionSeguimiento.envioCorreo => Icons.send_outlined,
      AccionSeguimiento.cierre => Icons.lock_outline,
      AccionSeguimiento.reapertura => Icons.lock_open_outlined,
    };

/// Bitácora del caso: cada movimiento con fecha, hora y usuario.
class LineaTiempo extends StatelessWidget {
  final List<Seguimiento> seguimientos;
  const LineaTiempo(this.seguimientos, {super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < seguimientos.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: ColoresInstitucionales.fondo,
                      child: Icon(_icono(seguimientos[i].accion),
                          size: 16, color: ColoresInstitucionales.primario),
                    ),
                    if (i < seguimientos.length - 1)
                      const Expanded(
                          child: VerticalDivider(width: 28, thickness: 1)),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${seguimientos[i].accion.etiqueta} · '
                            '${seguimientos[i].usuarioNombre}',
                            style: tema.textTheme.labelLarge),
                        Text(fmtFechaHora(seguimientos[i].fechaHora),
                            style: tema.textTheme.bodySmall),
                        const SizedBox(height: 4),
                        SelectableText(seguimientos[i].comentario),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
