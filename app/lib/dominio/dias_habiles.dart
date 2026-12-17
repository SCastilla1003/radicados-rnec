/// Días hábiles en Colombia: sin sábados, domingos ni festivos.
library;

DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

/// Domingo de Pascua (algoritmo gregoriano anónimo).
DateTime domingoDePascua(int anio) {
  final a = anio % 19;
  final b = anio ~/ 100;
  final c = anio % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final mes = (h + l - 7 * m + 114) ~/ 31;
  final dia = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime(anio, mes, dia);
}

/// Mueve la fecha al lunes siguiente si no cae en lunes (Ley Emiliani).
DateTime _alLunes(DateTime d) {
  final dias = (DateTime.monday - d.weekday + 7) % 7;
  return DateTime(d.year, d.month, d.day + dias);
}

/// Festivos de Colombia del año, a medianoche (hora local).
Set<DateTime> festivosColombia(int anio) {
  final pascua = domingoDePascua(anio);
  DateTime masPascua(int dias) =>
      DateTime(pascua.year, pascua.month, pascua.day + dias);
  return {
    // Fijos.
    DateTime(anio, 1, 1),
    DateTime(anio, 5, 1),
    DateTime(anio, 7, 20),
    DateTime(anio, 8, 7),
    DateTime(anio, 12, 8),
    DateTime(anio, 12, 25),
    // Se trasladan al lunes.
    for (final (mes, dia) in const [
      (1, 6), (3, 19), (6, 29), (8, 15), (10, 12), (11, 1), (11, 11),
    ])
      _alLunes(DateTime(anio, mes, dia)),
    // Según la Pascua.
    masPascua(-3),
    masPascua(-2),
    _alLunes(masPascua(43)),
    _alLunes(masPascua(64)),
    _alLunes(masPascua(71)),
  };
}

class CalendarioHabil {
  final Set<DateTime> _extra;
  final Map<int, Set<DateTime>> _festivosPorAnio = {};

  CalendarioHabil({Set<DateTime> diasNoHabilesExtra = const {}})
      : _extra = diasNoHabilesExtra.map(_soloFecha).toSet();

  bool esHabil(DateTime d) {
    final f = _soloFecha(d);
    if (f.weekday == DateTime.saturday || f.weekday == DateTime.sunday) {
      return false;
    }
    final festivos =
        _festivosPorAnio.putIfAbsent(f.year, () => festivosColombia(f.year));
    return !festivos.contains(f) && !_extra.contains(f);
  }

  /// Suma [n] días hábiles empezando a contar el día siguiente a [desde].
  DateTime sumarDiasHabiles(DateTime desde, int n) {
    var f = _soloFecha(desde);
    var contados = 0;
    while (contados < n) {
      f = DateTime(f.year, f.month, f.day + 1);
      if (esHabil(f)) contados++;
    }
    return f;
  }

  /// Días hábiles `d` con `hoy < d <= limite`; `-1` si [hoy] ya pasó [limite].
  int diasHabilesRestantes(DateTime hoy, DateTime limite) {
    final h = _soloFecha(hoy);
    final l = _soloFecha(limite);
    if (h.isAfter(l)) return -1;
    var n = 0;
    for (var f = DateTime(h.year, h.month, h.day + 1);
        !f.isAfter(l);
        f = DateTime(f.year, f.month, f.day + 1)) {
      if (esHabil(f)) n++;
    }
    return n;
  }
}
