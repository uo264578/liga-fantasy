/// Lo que hizo un jugador en un partido real.
class EstadisticasPartido {
  const EstadisticasPartido({
    required this.jugadorId,
    this.minutos = 0,
    this.goles = 0,
    this.asistencias = 0,
    this.golesEncajadosEquipo = 0,
    this.paradas = 0,
    this.penaltisParados = 0,
    this.penaltisFallados = 0,
    this.penaltisCometidos = 0,
    this.golesEnPropia = 0,
    this.amarillas = 0,
    this.rojas = 0,
    this.nota,
  });

  final int jugadorId;
  final int minutos;
  final int goles;
  final int asistencias;

  /// Goles que recibió su equipo en todo el partido.
  final int golesEncajadosEquipo;
  final int paradas;
  final int penaltisParados;
  final int penaltisFallados;
  final int penaltisCometidos;
  final int golesEnPropia;
  final int amarillas;
  final int rojas;

  /// Nota del partido de 0 a 10 (la que da la API). Puede no existir.
  final double? nota;
}
