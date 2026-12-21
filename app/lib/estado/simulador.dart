import 'dart:math';

import 'package:motor/motor.dart';

import '../datos/equipos.dart';
import '../datos/jugadores.dart';

/// Un partido de LaLiga inventado por el simulador.
class PartidoSimulado {
  const PartidoSimulado(this.localId, this.visitanteId, this.golesLocal, this.golesVisitante);
  final int localId;
  final int visitanteId;
  final int golesLocal;
  final int golesVisitante;
}

class JornadaSimulada {
  const JornadaSimulada(this.partidos, this.puntos);
  final List<PartidoSimulado> partidos;
  final Map<int, DesglosePuntos> puntos;
}

/// MIENTRAS NO HAY DATOS REALES: se inventa una jornada de LaLiga para poder
/// jugar. Los puntos se calculan con las mismas reglas del motor que se usarán
/// con las estadísticas de verdad.
JornadaSimulada simularJornada(int semilla, int jornada) {
  final azar = Random(semilla * 7919 + jornada);
  // Los 20 equipos se emparejan con el mismo sistema de calendario del motor.
  final cruces = Calendario([for (final e in equipos) '${e.id}'], semilla + 17)
      .jornada(jornada)
      .emparejamientos;

  final partidos = <PartidoSimulado>[];
  final puntos = <int, DesglosePuntos>{};
  const reglas = ReglasPuntuacion();

  int goles(int fuerza, int fuerzaRival) {
    final media = 1.35 * (fuerza / max(1, fuerzaRival)).clamp(0.5, 2.0);
    // Poisson sencillo
    final l = exp(-media);
    var k = 0;
    var p = 1.0;
    do {
      k++;
      p *= azar.nextDouble();
    } while (p > l);
    return min(k - 1, 6);
  }

  int fuerza(int equipoId) => catalogo
      .where((j) => j.equipoId == equipoId)
      .fold(0, (s, j) => s + j.precio);

  for (final c in cruces) {
    final local = int.parse(c.local), visitante = int.parse(c.visitante);
    final gl = goles((fuerza(local) * 1.1).round(), fuerza(visitante));
    final gv = goles(fuerza(visitante), (fuerza(local) * 1.1).round());
    partidos.add(PartidoSimulado(local, visitante, gl, gv));
    for (final (equipo, aFavor, enContra) in [(local, gl, gv), (visitante, gv, gl)]) {
      final plantilla = catalogo.where((j) => j.equipoId == equipo).toList();
      final minutos = <int, int>{};
      for (final j in plantilla) {
        final r = azar.nextDouble();
        final titular = j.posicion == Posicion.portero ? 0.9 : 0.72;
        minutos[j.id] = r < titular
            ? (azar.nextDouble() < 0.7 ? 90 : 60 + azar.nextInt(30))
            : r < titular + 0.15
                ? 10 + azar.nextInt(25)
                : 0;
      }
      final jugaron = plantilla.where((j) => minutos[j.id]! > 0).toList();
      final golesDe = <int, int>{}, asistenciasDe = <int, int>{};

      int? elegir(Map<Posicion, int> pesos, {int resto = 4, int? excepto}) {
        final candidatos = [
          for (final j in jugaron)
            if (j.id != excepto) (j.id, pesos[j.posicion]! * (minutos[j.id]! >= 60 ? 2 : 1)),
        ];
        final total = candidatos.fold(resto, (s, c) => s + c.$2);
        var r = azar.nextInt(total);
        for (final (id, peso) in candidatos) {
          if (r < peso) return id;
          r -= peso;
        }
        return null; // un jugador que no está en el catálogo
      }

      for (var g = 0; g < aFavor; g++) {
        final autor = elegir(const {
          Posicion.portero: 0,
          Posicion.defensa: 1,
          Posicion.medio: 3,
          Posicion.delantero: 6,
        });
        if (autor != null) golesDe[autor] = (golesDe[autor] ?? 0) + 1;
        if (azar.nextDouble() < 0.65) {
          final asistente = elegir(const {
            Posicion.portero: 0,
            Posicion.defensa: 2,
            Posicion.medio: 5,
            Posicion.delantero: 3,
          }, excepto: autor);
          if (asistente != null) asistenciasDe[asistente] = (asistenciasDe[asistente] ?? 0) + 1;
        }
      }

      for (final j in jugaron) {
        final g = golesDe[j.id] ?? 0, a = asistenciasDe[j.id] ?? 0;
        final amarilla = azar.nextDouble() < (j.posicion == Posicion.defensa ? 0.2 : 0.12) ? 1 : 0;
        final roja = azar.nextDouble() < 0.02 ? 1 : 0;
        final paradas = j.posicion == Posicion.portero ? azar.nextInt(6) : 0;
        final porteriaCero = enContra == 0 &&
            (j.posicion == Posicion.portero || j.posicion == Posicion.defensa);
        var nota = 6.3 +
            g * 0.9 +
            a * 0.5 +
            (porteriaCero ? 0.5 : 0) +
            paradas * 0.1 -
            amarilla * 0.3 -
            roja * 1.5 +
            (aFavor > enContra ? 0.3 : aFavor < enContra ? -0.3 : 0) +
            (azar.nextDouble() - 0.5) * 1.2;
        nota = nota.clamp(3.0, 10.0);
        puntos[j.id] = reglas.calcular(
          j.posicion,
          EstadisticasPartido(
            jugadorId: j.id,
            minutos: minutos[j.id]!,
            goles: g,
            asistencias: a,
            golesEncajadosEquipo: enContra,
            paradas: paradas,
            amarillas: amarilla,
            rojas: roja,
            nota: double.parse(nota.toStringAsFixed(1)),
          ),
        );
      }
    }
  }
  return JornadaSimulada(partidos, puntos);
}
