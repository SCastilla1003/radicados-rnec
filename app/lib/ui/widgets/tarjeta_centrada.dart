import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Tarjeta centrada con el encabezado del programa, para inicio de sesión y
/// configuración inicial.
class TarjetaCentrada extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final Widget child;

  const TarjetaCentrada(
      {super.key, required this.titulo, this.subtitulo, required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.mark_email_read_outlined,
                    size: 40, color: ColoresInstitucionales.primario),
                const SizedBox(height: 8),
                Text('Control de Correspondencia',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.titleLarge?.copyWith(
                        color: ColoresInstitucionales.primario,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(titulo, style: tema.textTheme.titleMedium),
                        if (subtitulo != null) ...[
                          const SizedBox(height: 4),
                          Text(subtitulo!, style: tema.textTheme.bodySmall),
                        ],
                        const SizedBox(height: 20),
                        child,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
