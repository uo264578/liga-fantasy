import 'posicion.dart';

/// Un futbolista de LaLiga tal y como aparece en el juego (en su carta).
class Jugador {
  const Jugador({
    required this.id,
    required this.nombre,
    required this.equipoId,
    required this.equipo,
    required this.posicion,
    required this.precio,
    this.dorsal,
  });

  /// Mismo id que en la fuente de datos (ESPN), para cruzar las estadísticas.
  final int id;
  final String nombre;
  final int equipoId;
  final String equipo;
  final Posicion posicion;

  /// En millones. De momento es fijo toda la temporada.
  final int precio;
  final int? dorsal;

  @override
  String toString() => '$nombre (${posicion.abreviatura}, $equipo, $precio M)';
}
