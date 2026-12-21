import 'package:motor/motor.dart';

/// Jugadores alineables: solo la primera plantilla (se rellena al cargar los
/// datos de LaLiga).
List<Jugador> catalogo = [];

/// Todos los jugadores, también los del filial (para leer partidas guardadas).
Map<int, Jugador> jugadorPorId = {};

/// Puntos de cada jugador en lo que va de temporada (hasta la jornada que se
/// está jugando en nuestra liga).
Map<int, int> puntosTemporada = {};
