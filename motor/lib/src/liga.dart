import 'calendario.dart';
import 'jugador.dart';
import 'puntuacion.dart';

/// Ajustes que elige quien crea la liga.
class ConfigLiga {
  const ConfigLiga({
    this.presupuestoInicial = 100,
    this.millonesPorPuntoLiga = 1,
    this.puntosVictoria = 3,
    this.puntosEmpate = 1,
    this.puntosDerrota = 0,
  });

  final int presupuestoInicial;
  final int millonesPorPuntoLiga;
  final int puntosVictoria;
  final int puntosEmpate;
  final int puntosDerrota;
}

/// Lo que se sabe de un partido real de LaLiga en una jornada.
enum EstadoPartidoReal { porJugar, enJuego, terminado, aplazado }

/// Puntos de los jugadores en una jornada real de LaLiga.
class PuntosJornada {
  PuntosJornada({required this.estadoPorEquipo, required this.puntosPorJugador, this.provisionales = const {}});

  /// Estado del partido de cada equipo (por id de equipo).
  final Map<int, EstadoPartidoReal> estadoPorEquipo;

  /// Desglose de puntos de cada jugador que jugó (por id de jugador).
  final Map<int, DesglosePuntos> puntosPorJugador;

  /// Puntos de un jugador, o null si su partido todavía no ha terminado
  /// (por jugar, en juego o aplazado). Si terminó y no jugó, son 0.
  int? puntosDe(Jugador j) {
    if (estadoPorEquipo[j.equipoId] != EstadoPartidoReal.terminado) return null;
    return puntosPorJugador[j.id]?.total ?? 0;
  }

  /// Puntos provisionales de los jugadores cuyo partido está en juego.
  final Map<int, DesglosePuntos> provisionales;

  /// Los puntos que lleva ahora: los definitivos, o los provisionales si su
  /// partido está en juego (0 si todavía no ha salido). null si no ha empezado.
  int? puntosAhoraDe(Jugador j) {
    final definitivo = puntosDe(j);
    if (definitivo != null) return definitivo;
    if (estadoPorEquipo[j.equipoId] != EstadoPartidoReal.enJuego) return null;
    return provisionales[j.id]?.total ?? 0;
  }

  bool enJuego(Jugador j) => estadoPorEquipo[j.equipoId] == EstadoPartidoReal.enJuego;
}

class ResultadoEnfrentamiento {
  const ResultadoEnfrentamiento({
    required this.emparejamiento,
    required this.puntosLocal,
    required this.puntosVisitante,
    required this.pendiente,
  });

  final Emparejamiento emparejamiento;

  /// Puntos fantasy que llevan (si está pendiente, solo los que ya se saben).
  final int puntosLocal;
  final int puntosVisitante;

  /// true si algún jugador de las dos alineaciones no ha terminado su partido
  /// (por ejemplo, porque se aplazó). No cuenta hasta que se juegue.
  final bool pendiente;

  String? get ganador {
    if (pendiente || puntosLocal == puntosVisitante) return null;
    return puntosLocal > puntosVisitante ? emparejamiento.local : emparejamiento.visitante;
  }
}

ResultadoEnfrentamiento resolverEnfrentamiento(
  Emparejamiento e,
  Map<String, List<Jugador>> alineaciones,
  PuntosJornada puntos,
) {
  var pendiente = false;
  int sumar(String participante) {
    // Sin alineación = 0 puntos (se le olvidó hacerla).
    final jugadores = alineaciones[participante] ?? const <Jugador>[];
    var total = 0;
    for (final j in jugadores) {
      final p = puntos.puntosDe(j);
      if (p == null) {
        pendiente = true;
        // Mientras se juega, el marcador va con los puntos provisionales.
        total += puntos.puntosAhoraDe(j) ?? 0;
      } else {
        total += p;
      }
    }
    return total;
  }

  final local = sumar(e.local);
  final visitante = sumar(e.visitante);
  return ResultadoEnfrentamiento(
    emparejamiento: e,
    puntosLocal: local,
    puntosVisitante: visitante,
    pendiente: pendiente,
  );
}

class FilaClasificacion {
  FilaClasificacion(this.participante);
  final String participante;
  int jugados = 0, ganados = 0, empatados = 0, perdidos = 0, puntos = 0;
  int puntosFantasyAFavor = 0, puntosFantasyEnContra = 0;
}

/// Clasificación con los enfrentamientos ya cerrados (los pendientes no cuentan).
/// Desempate: puntos de liga, luego puntos fantasy a favor, luego nombre.
List<FilaClasificacion> clasificacion(
  List<String> participantes,
  Iterable<ResultadoEnfrentamiento> resultados, [
  ConfigLiga config = const ConfigLiga(),
]) {
  final filas = {for (final p in participantes) p: FilaClasificacion(p)};
  for (final r in resultados) {
    if (r.pendiente) continue;
    final l = filas[r.emparejamiento.local]!;
    final v = filas[r.emparejamiento.visitante]!;
    for (final (fila, aFavor, enContra) in [
      (l, r.puntosLocal, r.puntosVisitante),
      (v, r.puntosVisitante, r.puntosLocal),
    ]) {
      fila.jugados++;
      fila.puntosFantasyAFavor += aFavor;
      fila.puntosFantasyEnContra += enContra;
      if (aFavor > enContra) {
        fila.ganados++;
        fila.puntos += config.puntosVictoria;
      } else if (aFavor == enContra) {
        fila.empatados++;
        fila.puntos += config.puntosEmpate;
      } else {
        fila.perdidos++;
        fila.puntos += config.puntosDerrota;
      }
    }
  }
  return filas.values.toList()
    ..sort((a, b) {
      final porPuntos = b.puntos.compareTo(a.puntos);
      if (porPuntos != 0) return porPuntos;
      final porFantasy = b.puntosFantasyAFavor.compareTo(a.puntosFantasyAFavor);
      if (porFantasy != 0) return porFantasy;
      return a.participante.compareTo(b.participante);
    });
}

/// Presupuesto para la próxima jornada: el inicial, más lo ganado por cada
/// punto de liga conseguido hasta ahora, más [extra] (por ejemplo, el álbum).
int presupuestoDe(FilaClasificacion fila, [ConfigLiga config = const ConfigLiga(), int extra = 0]) =>
    config.presupuestoInicial + fila.puntos * config.millonesPorPuntoLiga + extra;
