import 'package:material_ui/material_ui.dart';

class ErrorConexionPantalla extends StatelessWidget {
  final Object error;
  final VoidCallback alReintentar;

  const ErrorConexionPantalla(
      {super.key, required this.error, required this.alReintentar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined,
                      size: 48, color: tema.colorScheme.error),
                  const SizedBox(height: 16),
                  Text(
                    'No se pudo conectar con la base de datos. Verifique que '
                    'el servicio de MySQL esté iniciado.',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: alReintentar,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                  const SizedBox(height: 16),
                  ExpansionTile(
                    title: Text('Detalle técnico',
                        style: tema.textTheme.bodySmall),
                    children: [
                      SelectableText('$error', style: tema.textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
