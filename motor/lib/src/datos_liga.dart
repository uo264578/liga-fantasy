import 'estadisticas.dart';
import 'jugador.dart';
import 'liga.dart';
import 'posicion.dart';
import 'puntuacion.dart';

/// Un club de la temporada (sin escudo: el juego dibuja uno con sus colores).
class EquipoLiga {
  const EquipoLiga({required this.id, required this.nombre, required this.siglas, this.color, this.color2});

  final int id;
  final String nombre;
  final String siglas;

  /// Colores en hexadecimal ("ffffff"), si la fuente los da.
  final String? color;
  final String? color2;

  Map<String, dynamic> toJson() => {'id': id, 'n': nombre, 's': siglas, 'c': color, 'c2': color2};

  factory EquipoLiga.fromJson(Map<String, dynamic> m) => EquipoLiga(
        id: m['id'] as int,
        nombre: m['n'] as String,
        siglas: m['s'] as String,
        color: m['c'] as String?,
        color2: m['c2'] as String?,
      );
}

/// Un partido real de LaLiga.
class PartidoLiga {
  const PartidoLiga({
    required this.id,
    required this.fecha,
    required this.localId,
    required this.visitanteId,
    required this.estado,
    this.golesLocal,
    this.golesVisitante,
    this.minuto,
  });

  final int id;
  final DateTime fecha;
  final int localId;
  final int visitanteId;
  final EstadoPartidoReal estado;
  final int? golesLocal;
  final int? golesVisitante;

  /// Minuto por el que va (solo si está en juego).
  final int? minuto;

  int golesEncajadosPor(int equipoId) => (equipoId == localId ? golesVisitante : golesLocal) ?? 0;
  bool juega(int equipoId) => equipoId == localId || equipoId == visitanteId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'f': fecha.toUtc().toIso8601String(),
        'l': localId,
        'v': visitanteId,
        'e': estado.name,
        'gl': golesLocal,
        'gv': golesVisitante,
        if (minuto != null) 'm': minuto,
      };

  factory PartidoLiga.fromJson(Map<String, dynamic> m) => PartidoLiga(
        id: m['id'] as int,
        fecha: DateTime.parse(m['f'] as String),
        localId: m['l'] as int,
        visitanteId: m['v'] as int,
        estado: EstadoPartidoReal.values.byName(m['e'] as String),
        golesLocal: m['gl'] as int?,
        golesVisitante: m['gv'] as int?,
        minuto: m['m'] as int?,
      );
}

List<int> estadisticasALista(EstadisticasPartido e) => [
      e.jugadorId,
      e.minutos,
      e.goles,
      e.asistencias,
      e.golesEncajadosEquipo,
      e.paradas,
      e.penaltisParados,
      e.penaltisFallados,
      e.penaltisCometidos,
      e.golesEnPropia,
      e.amarillas,
      e.rojas,
      e.nota == null ? -1 : (e.nota! * 10).round(),
    ];

EstadisticasPartido estadisticasDeLista(List<dynamic> l) => EstadisticasPartido(
      jugadorId: l[0] as int,
      minutos: l[1] as int,
      goles: l[2] as int,
      asistencias: l[3] as int,
      golesEncajadosEquipo: l[4] as int,
      paradas: l[5] as int,
      penaltisParados: l[6] as int,
      penaltisFallados: l[7] as int,
      penaltisCometidos: l[8] as int,
      golesEnPropia: l[9] as int,
      amarillas: l[10] as int,
      rojas: l[11] as int,
      nota: (l[12] as int) < 0 ? null : (l[12] as int) / 10,
    );

/// Todos los datos reales de la temporada que necesita el juego.
class DatosLiga {
  DatosLiga({
    required this.temporada,
    required this.generado,
    required this.equipos,
    required this.jugadores,
    required this.jornadas,
    required this.estadisticas,
    this.enVivo = const {},
    DateTime? plantillas,
  })  : plantillas = plantillas ?? generado,
        jugadorPorId = {for (final j in jugadores) j.id: j};

  /// Estadísticas provisionales de los partidos que se están jugando.
  final Map<int, List<EstadisticasPartido>> enVivo;

  /// Cuándo se descargaron por última vez los equipos y las plantillas.
  final DateTime plantillas;

  final String temporada;
  final DateTime generado;
  final List<EquipoLiga> equipos;
  final List<Jugador> jugadores;

  /// jornadas[0] es la jornada 1.
  final List<List<PartidoLiga>> jornadas;

  /// Estadísticas de cada partido terminado (por id de partido).
  final Map<int, List<EstadisticasPartido>> estadisticas;
  final Map<int, Jugador> jugadorPorId;

  bool jornadaTerminada(int n) => jornadas[n - 1].every(
      (p) => p.estado == EstadoPartidoReal.terminado || p.estado == EstadoPartidoReal.aplazado);

  /// Primera jornada que todavía no ha terminado (o la última si acabó todo).
  int get jornadaEnCurso {
    for (var n = 1; n <= jornadas.length; n++) {
      if (!jornadaTerminada(n)) return n;
    }
    return jornadas.length;
  }

  /// Cuándo empieza la jornada [n] (y se cierra el 11): su primer partido,
  /// sin contar los adelantados semanas antes (p. ej. por la Supercopa), que
  /// harían que la jornada se cerrara antes que las anteriores.
  DateTime inicioJornada(int n) => inicioDeFechas([for (final p in jornadas[n - 1]) p.fecha]);

  /// Puntos de todos los jugadores en la jornada [n].
  PuntosJornada puntosDeJornada(int n, [ReglasPuntuacion reglas = const ReglasPuntuacion()]) {
    final estado = <int, EstadoPartidoReal>{};
    final puntos = <int, DesglosePuntos>{};
    final provisionales = <int, DesglosePuntos>{};
    for (final p in jornadas[n - 1]) {
      // Si un partido aplazado ya se jugó, sus estadísticas están y cuenta.
      final vivo = enVivo[p.id];
      final e = estadisticas.containsKey(p.id)
          ? EstadoPartidoReal.terminado
          : vivo != null
              ? EstadoPartidoReal.enJuego
              : p.estado;
      estado[p.localId] = e;
      estado[p.visitanteId] = e;
      for (final s in estadisticas[p.id] ?? const <EstadisticasPartido>[]) {
        final j = jugadorPorId[s.jugadorId];
        if (j != null) puntos[s.jugadorId] = reglas.calcular(j.posicion, s);
      }
      if (!estadisticas.containsKey(p.id)) {
        for (final s in vivo ?? const <EstadisticasPartido>[]) {
          final j = jugadorPorId[s.jugadorId];
          if (j != null) provisionales[s.jugadorId] = reglas.calcular(j.posicion, s);
        }
      }
    }
    return PuntosJornada(estadoPorEquipo: estado, puntosPorJugador: puntos, provisionales: provisionales);
  }

  /// Puntos de cada jugador sumando los partidos jugados antes de [antesDe]
  /// (todos si es null).
  Map<int, int> puntosTemporada({DateTime? antesDe, ReglasPuntuacion reglas = const ReglasPuntuacion()}) {
    final total = <int, int>{};
    for (final jornada in jornadas) {
      for (final p in jornada) {
        if (antesDe != null && !p.fecha.isBefore(antesDe)) continue;
        for (final s in estadisticas[p.id] ?? const <EstadisticasPartido>[]) {
          final j = jugadorPorId[s.jugadorId];
          if (j != null) total[j.id] = (total[j.id] ?? 0) + reglas.calcular(j.posicion, s).total;
        }
      }
    }
    return total;
  }

  /// Jugadores de la primera plantilla: los dorsales del 1 al 25 (en LaLiga
  /// los del filial llevan del 26 en adelante) y cualquiera que ya haya
  /// jugado en Liga esta temporada.
  List<Jugador> get primeraPlantilla {
    final jugaron = <int>{
      for (final l in estadisticas.values)
        for (final s in l)
          if (s.minutos > 0) s.jugadorId,
    };
    return [
      for (final j in jugadores)
        if ((j.dorsal != null && j.dorsal! >= 1 && j.dorsal! <= 25) || jugaron.contains(j.id)) j,
    ];
  }

  /// Estadísticas de un jugador en la jornada [n] (null si no jugó o falta).
  EstadisticasPartido? estadisticasDe(int jugadorId, int n) {
    for (final p in jornadas[n - 1]) {
      for (final s in estadisticas[p.id] ?? const <EstadisticasPartido>[]) {
        if (s.jugadorId == jugadorId) return s;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'temporada': temporada,
        'generado': generado.toUtc().toIso8601String(),
        'equipos': [for (final e in equipos) e.toJson()],
        'jugadores': [
          for (final j in jugadores)
            {'id': j.id, 'n': j.nombre, 'e': j.equipoId, 'p': j.posicion.abreviatura, 'd': j.dorsal, 'pr': j.precio},
        ],
        'jornadas': [
          for (final j in jornadas) [for (final p in j) p.toJson()],
        ],
        'estadisticas': {
          for (final e in estadisticas.entries) '${e.key}': [for (final s in e.value) estadisticasALista(s)],
        },
        if (enVivo.isNotEmpty)
          'vivo': {
            for (final e in enVivo.entries) '${e.key}': [for (final s in e.value) estadisticasALista(s)],
          },
        'plantillas': plantillas.toUtc().toIso8601String(),
      };

  factory DatosLiga.fromJson(Map<String, dynamic> m) {
    final equipos = [for (final e in m['equipos'] as List) EquipoLiga.fromJson(e as Map<String, dynamic>)];
    final nombres = {for (final e in equipos) e.id: e.nombre};
    return DatosLiga(
      temporada: m['temporada'] as String,
      generado: DateTime.parse(m['generado'] as String),
      equipos: equipos,
      jugadores: [
        for (final j in m['jugadores'] as List)
          Jugador(
            id: j['id'] as int,
            nombre: j['n'] as String,
            equipoId: j['e'] as int,
            equipo: nombres[j['e']] ?? '',
            posicion: Posicion.values.firstWhere((p) => p.abreviatura == j['p']),
            precio: j['pr'] as int,
            dorsal: j['d'] as int?,
          ),
      ],
      jornadas: [
        for (final j in m['jornadas'] as List)
          [for (final p in j as List) PartidoLiga.fromJson(p as Map<String, dynamic>)],
      ],
      estadisticas: {
        for (final e in (m['estadisticas'] as Map).entries)
          int.parse(e.key as String): [for (final s in e.value as List) estadisticasDeLista(s as List)],
      },
      enVivo: {
        for (final e in ((m['vivo'] as Map?) ?? const {}).entries)
          int.parse(e.key as String): [for (final s in e.value as List) estadisticasDeLista(s as List)],
      },
      plantillas: m['plantillas'] == null ? null : DateTime.parse(m['plantillas'] as String),
    );
  }
}

/// El primer partido del bloque principal de una jornada: el más temprano de
/// los que se juegan como mucho 4 días antes de la mediana.
DateTime inicioDeFechas(List<DateTime> fechas) {
  final orden = [...fechas]..sort();
  final limite = orden[orden.length ~/ 2].subtract(const Duration(days: 4));
  return orden.firstWhere((f) => !f.isBefore(limite));
}
