/// Largo de un texto contado como lo cuenta MySQL en VARCHAR (caracteres,
/// no unidades UTF-16: un emoji cuenta 1).
int largoTexto(String s) => s.runes.length;

/// Devuelve [mensaje] si [valor] (sin espacios a los lados) supera [maximo]
/// caracteres; si no, `null`.
String? superaLargo(String? valor, int maximo, String mensaje) =>
    (valor != null && largoTexto(valor.trim()) > maximo) ? mensaje : null;

/// Recorta [s] a [maximo] caracteres.
String recortar(String s, int maximo) => largoTexto(s) <= maximo
    ? s
    : String.fromCharCodes(s.runes.take(maximo));
