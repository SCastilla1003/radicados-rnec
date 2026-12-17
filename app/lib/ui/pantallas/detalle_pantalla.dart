import 'package:material_ui/material_ui.dart';

/// Provisional: se completa en la Tarea 12.
class DetallePantalla extends StatelessWidget {
  final int solicitudId;
  const DetallePantalla(this.solicitudId, {super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: const Text('Detalle')));
}
