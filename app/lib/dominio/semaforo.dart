import 'dias_habiles.dart';

enum ColorSemaforo {
  verde('A tiempo'),
  amarillo('Por vencer'),
  rojo('Vencido'),
  gris('Cerrado');

  final String etiqueta;
  const ColorSemaforo(this.etiqueta);
}

ColorSemaforo calcularSemaforo({
  required DateTime hoy,
  required DateTime fechaLimite,
  required bool cerrado,
  required CalendarioHabil calendario,
}) {
  if (cerrado) return ColorSemaforo.gris;
  final restantes = calendario.diasHabilesRestantes(hoy, fechaLimite);
  if (restantes < 0) return ColorSemaforo.rojo;
  if (restantes <= 2) return ColorSemaforo.amarillo;
  return ColorSemaforo.verde;
}
