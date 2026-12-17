import 'package:intl/intl.dart';

final _fecha = DateFormat('dd/MM/yyyy', 'es_CO');
final _fechaHora = DateFormat('dd/MM/yyyy h:mm a', 'es_CO');

String fmtFecha(DateTime d) => _fecha.format(d);

String fmtFechaHora(DateTime d) => _fechaHora.format(d);

/// Tamaño de archivo legible: `512 B`, `2 KB`, `10,0 MB`.
String fmtTamano(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
}
