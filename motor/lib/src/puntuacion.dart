import 'estadisticas.dart';
import 'posicion.dart';

/// Un concepto de la puntuación ("Gol", "Amarilla"…) y los puntos que suma.
class Concepto {
  const Concepto(this.nombre, this.puntos);
  final String nombre;
  final int puntos;

  @override
  String toString() => '$nombre ${puntos >= 0 ? '+' : ''}$puntos';
}

class DesglosePuntos {
  const DesglosePuntos(this.conceptos);
  final List<Concepto> conceptos;

  int get total => conceptos.fold(0, (suma, c) => suma + c.puntos);

  @override
  String toString() => '$total (${conceptos.join(', ')})';
}

/// Tabla de puntos al estilo Biwenger / LaLiga Fantasy.
/// Todos los valores se pueden cambiar al crear la regla, por si hay que
/// equilibrar el juego más adelante. Está explicada en docs/reglamento.md.
class ReglasPuntuacion {
  const ReglasPuntuacion({
    this.jugarPoco = 1,
    this.jugar60 = 2,
    this.gol = const {
      Posicion.portero: 10,
      Posicion.defensa: 6,
      Posicion.medio: 5,
      Posicion.delantero: 4,
    },
    this.asistencia = 3,
    this.porteriaACero = const {
      Posicion.portero: 4,
      Posicion.defensa: 3,
      Posicion.medio: 1,
      Posicion.delantero: 0,
    },
    this.cadaDosGolesEncajados = -1,
    this.cadaTresParadas = 1,
    this.penaltiParado = 5,
    this.penaltiFallado = -2,
    this.penaltiCometido = -1,
    this.golEnPropia = -2,
    this.amarilla = -1,
    this.roja = -3,
  });

  final int jugarPoco;
  final int jugar60;
  final Map<Posicion, int> gol;
  final int asistencia;
  final Map<Posicion, int> porteriaACero;
  final int cadaDosGolesEncajados;
  final int cadaTresParadas;
  final int penaltiParado;
  final int penaltiFallado;
  final int penaltiCometido;
  final int golEnPropia;
  final int amarilla;
  final int roja;

  /// Puntos extra según la nota del partido.
  int puntosPorNota(double nota) {
    if (nota >= 8.5) return 4;
    if (nota >= 8.0) return 3;
    if (nota >= 7.5) return 2;
    if (nota >= 7.0) return 1;
    if (nota < 5.0) return -2;
    if (nota < 6.0) return -1;
    return 0;
  }

  DesglosePuntos calcular(Posicion posicion, EstadisticasPartido e) {
    if (e.minutos <= 0) return const DesglosePuntos([]);
    final c = <Concepto>[];
    void sumar(String nombre, int puntos) {
      if (puntos != 0) c.add(Concepto(nombre, puntos));
    }

    final jugo60 = e.minutos >= 60;
    sumar(jugo60 ? 'Jugar 60 min o más' : 'Jugar menos de 60 min',
        jugo60 ? jugar60 : jugarPoco);
    sumar('Goles (${e.goles})', e.goles * gol[posicion]!);
    sumar('Asistencias (${e.asistencias})', e.asistencias * asistencia);

    if (jugo60 && e.golesEncajadosEquipo == 0) {
      sumar('Portería a cero', porteriaACero[posicion]!);
    }
    if (posicion == Posicion.portero || posicion == Posicion.defensa) {
      sumar('Goles encajados (${e.golesEncajadosEquipo})',
          (e.golesEncajadosEquipo ~/ 2) * cadaDosGolesEncajados);
    }
    if (posicion == Posicion.portero) {
      sumar('Paradas (${e.paradas})', (e.paradas ~/ 3) * cadaTresParadas);
    }
    sumar('Penaltis parados', e.penaltisParados * penaltiParado);
    sumar('Penaltis fallados', e.penaltisFallados * penaltiFallado);
    sumar('Penaltis cometidos', e.penaltisCometidos * penaltiCometido);
    sumar('Goles en propia', e.golesEnPropia * golEnPropia);
    sumar('Amarillas', e.amarillas * amarilla);
    sumar('Roja', e.rojas * roja);
    if (e.nota != null) {
      sumar('Nota ${e.nota!.toStringAsFixed(1)}', puntosPorNota(e.nota!));
    }
    return DesglosePuntos(c);
  }
}
