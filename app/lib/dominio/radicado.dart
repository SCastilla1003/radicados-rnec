/// `RAD-2026-0001`: prefijo, año y consecutivo con mínimo 4 dígitos.
String formatearRadicado(String prefijo, int anio, int numero) =>
    '$prefijo-$anio-${numero.toString().padLeft(4, '0')}';
