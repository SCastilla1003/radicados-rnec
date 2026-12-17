import 'package:material_ui/material_ui.dart';

import '../../dominio/semaforo.dart';
import '../tema.dart';

/// Punto de color con su etiqueta: el color nunca va solo.
class SemaforoEtiqueta extends StatelessWidget {
  final ColorSemaforo color;

  /// Solo el punto, con la etiqueta como tooltip (para tablas angostas).
  final bool compacto;

  const SemaforoEtiqueta(this.color, {super.key, this.compacto = false});

  @override
  Widget build(BuildContext context) {
    final punto = Container(
      width: 12,
      height: 12,
      decoration:
          BoxDecoration(color: colorDeSemaforo(color), shape: BoxShape.circle),
    );
    if (compacto) return Tooltip(message: color.etiqueta, child: punto);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        punto,
        const SizedBox(width: 8),
        Flexible(
          child: Text(color.etiqueta,
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
