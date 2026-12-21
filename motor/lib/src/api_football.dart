import 'estadisticas.dart';
import 'liga.dart';
import 'posicion.dart';

/// Conversión de las respuestas de API-Football (v3) a datos del juego.
/// Documentación: https://www.api-football.com/documentation-v3
const idLaLiga = 140;

/// Un partido de la jornada, sacado de /fixtures.
class PartidoApi {
  PartidoApi({
    required this.id,
    required this.estadoCorto,
    required this.localId,
    required this.local,
    required this.visitanteId,
    required this.visitante,
    this.golesLocal,
    this.golesVisitante,
    this.fecha,
  });

  factory PartidoApi.desdeJson(Map<String, dynamic> json) {
    final equipos = json['teams'] as Map<String, dynamic>;
    final goles = json['goals'] as Map<String, dynamic>?;
    final fixture = json['fixture'] as Map<String, dynamic>;
    return PartidoApi(
      id: fixture['id'] as int,
      fecha: fixture['date'] as String?,
      estadoCorto: (fixture['status'] as Map<String, dynamic>)['short'] as String,
      localId: equipos['home']['id'] as int,
      local: equipos['home']['name'] as String,
      visitanteId: equipos['away']['id'] as int,
      visitante: equipos['away']['name'] as String,
      golesLocal: goles?['home'] as int?,
      golesVisitante: goles?['away'] as int?,
    );
  }

  final int id;
  final String estadoCorto;
  final int localId;
  final String local;
  final int visitanteId;
  final String visitante;
  final int? golesLocal;
  final int? golesVisitante;
  final String? fecha;

  EstadoPartidoReal get estado {
    switch (estadoCorto) {
      case 'FT':
      case 'AET':
      case 'PEN':
        return EstadoPartidoReal.terminado;
      case 'PST':
      case 'CANC':
      case 'ABD':
      case 'SUSP':
      case 'INT':
        return EstadoPartidoReal.aplazado;
      case 'TBD':
      case 'NS':
        return EstadoPartidoReal.porJugar;
      default:
        return EstadoPartidoReal.enJuego;
    }
  }

  int golesEncajadosPor(int equipoId) =>
      (equipoId == localId ? golesVisitante : golesLocal) ?? 0;

  @override
  String toString() {
    final marcador = golesLocal == null ? 'vs' : '$golesLocal-$golesVisitante';
    return '$local $marcador $visitante [$estadoCorto]';
  }
}

/// Lo que hizo un jugador en un partido, con sus datos básicos.
class ActuacionApi {
  const ActuacionApi({
    required this.jugadorId,
    required this.nombre,
    required this.equipoId,
    required this.equipo,
    required this.posicion,
    required this.estadisticas,
  });

  final int jugadorId;
  final String nombre;
  final int equipoId;
  final String equipo;

  /// La posición con la que jugó ese partido (puede ser null).
  final Posicion? posicion;
  final EstadisticasPartido estadisticas;
}

int _entero(dynamic v) => v is int ? v : (v is num ? v.toInt() : 0);

/// Junta /fixtures/players y /fixtures/events de un partido.
List<ActuacionApi> actuacionesDesdeApi(
  PartidoApi partido,
  Map<String, dynamic> respuestaJugadores,
  Map<String, dynamic>? respuestaEventos,
) {
  final enPropia = <int, int>{};
  for (final ev in (respuestaEventos?['response'] as List? ?? const [])) {
    final e = ev as Map<String, dynamic>;
    if (e['type'] == 'Goal' && e['detail'] == 'Own Goal') {
      final id = (e['player'] as Map<String, dynamic>?)?['id'];
      if (id is int) enPropia[id] = (enPropia[id] ?? 0) + 1;
    }
  }

  final resultado = <ActuacionApi>[];
  for (final bloque in respuestaJugadores['response'] as List) {
    final equipo = bloque['team'] as Map<String, dynamic>;
    final equipoId = equipo['id'] as int;
    for (final p in bloque['players'] as List) {
      final jugador = p['player'] as Map<String, dynamic>;
      final stats = (p['statistics'] as List).first as Map<String, dynamic>;
      final games = stats['games'] as Map<String, dynamic>? ?? const {};
      final goals = stats['goals'] as Map<String, dynamic>? ?? const {};
      final cards = stats['cards'] as Map<String, dynamic>? ?? const {};
      final penalty = stats['penalty'] as Map<String, dynamic>? ?? const {};
      final id = jugador['id'] as int;
      final nota = double.tryParse('${games['rating'] ?? ''}');
      resultado.add(ActuacionApi(
        jugadorId: id,
        nombre: jugador['name'] as String,
        equipoId: equipoId,
        equipo: equipo['name'] as String,
        posicion: Posicion.desdeApi(games['position'] as String?),
        estadisticas: EstadisticasPartido(
          jugadorId: id,
          minutos: _entero(games['minutes']),
          goles: _entero(goals['total']),
          asistencias: _entero(goals['assists']),
          golesEncajadosEquipo: partido.golesEncajadosPor(equipoId),
          paradas: _entero(goals['saves']),
          penaltisParados: _entero(penalty['saved']),
          penaltisFallados: _entero(penalty['missed']),
          penaltisCometidos: _entero(penalty['commited']),
          golesEnPropia: enPropia[id] ?? 0,
          amarillas: _entero(cards['yellow']),
          rojas: _entero(cards['red']),
          nota: nota,
        ),
      ));
    }
  }
  return resultado;
}
