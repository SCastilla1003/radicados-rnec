import 'package:material_ui/material_ui.dart';

import '../dominio/semaforo.dart';

/// Paleta provisional. Se reemplaza por la paleta oficial que entregue la
/// entidad (ver diseño, sección 10).
abstract final class ColoresInstitucionales {
  static const primario = Color(0xFF1F3A68);
  static const secundario = Color(0xFFC8A200);
  static const fondo = Color(0xFFF5F6F8);
  static const texto = Color(0xFF1C1C1C);
  static const borde = Color(0xFFDDE1E7);
}

Color colorDeSemaforo(ColorSemaforo c) => switch (c) {
      ColorSemaforo.verde => const Color(0xFF2E7D32),
      ColorSemaforo.amarillo => const Color(0xFFF9A825),
      ColorSemaforo.rojo => const Color(0xFFC62828),
      ColorSemaforo.gris => const Color(0xFF9E9E9E),
    };

ThemeData temaInstitucional() {
  final esquema = ColorScheme.fromSeed(
    seedColor: ColoresInstitucionales.primario,
    primary: ColoresInstitucionales.primario,
    secondary: ColoresInstitucionales.secundario,
    surface: Colors.white,
  );
  const radio = BorderRadius.all(Radius.circular(8));
  return ThemeData(
    colorScheme: esquema,
    scaffoldBackgroundColor: ColoresInstitucionales.fondo,
    appBarTheme: const AppBarTheme(
      backgroundColor: ColoresInstitucionales.primario,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    cardTheme: const CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radio,
        side: BorderSide(color: ColoresInstitucionales.borde),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: radio),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
    ),
    dividerTheme: const DividerThemeData(color: ColoresInstitucionales.borde),
  );
}
