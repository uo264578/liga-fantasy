import 'dart:ui';

/// Cómo se dibuja la camiseta.
enum Diseno { lisa, rayas, franja }

/// Un club de LaLiga. Sin escudo oficial: se dibuja uno propio con sus
/// colores y sus siglas.
class Equipo {
  const Equipo(this.id, this.nombre, this.siglas, this.color, this.color2,
      [this.diseno = Diseno.lisa]);

  final int id;
  final String nombre;
  final String siglas;
  final Color color;
  final Color color2;
  final Diseno diseno;
}

const equipos = <Equipo>[
  Equipo(1, 'Real Madrid', 'RMA', Color(0xFFFAFAFA), Color(0xFF6B3FA0)),
  Equipo(2, 'Barcelona', 'BAR', Color(0xFFA50044), Color(0xFF004D98), Diseno.rayas),
  Equipo(3, 'Atlético de Madrid', 'ATM', Color(0xFFCB3524), Color(0xFFFAFAFA), Diseno.rayas),
  Equipo(4, 'Athletic Club', 'ATH', Color(0xFFEE2523), Color(0xFFFAFAFA), Diseno.rayas),
  Equipo(5, 'Villarreal', 'VIL', Color(0xFFFFE04D), Color(0xFF005187)),
  Equipo(6, 'Real Betis', 'BET', Color(0xFF00954C), Color(0xFFFAFAFA), Diseno.rayas),
  Equipo(7, 'Real Sociedad', 'RSO', Color(0xFF0067B1), Color(0xFFFAFAFA), Diseno.rayas),
  Equipo(8, 'Sevilla', 'SEV', Color(0xFFFAFAFA), Color(0xFFD71920)),
  Equipo(9, 'Valencia', 'VAL', Color(0xFFFAFAFA), Color(0xFF1A1A1A)),
  Equipo(10, 'Celta', 'CEL', Color(0xFF8AC3EE), Color(0xFFFAFAFA)),
  Equipo(11, 'Osasuna', 'OSA', Color(0xFFD91A21), Color(0xFF0A346F)),
  Equipo(12, 'Mallorca', 'MLL', Color(0xFFE20613), Color(0xFF1A1A1A)),
  Equipo(13, 'Rayo Vallecano', 'RAY', Color(0xFFFAFAFA), Color(0xFFE53027), Diseno.franja),
  Equipo(14, 'Getafe', 'GET', Color(0xFF005999), Color(0xFFFAFAFA)),
  Equipo(15, 'Girona', 'GIR', Color(0xFFCD2534), Color(0xFFFAFAFA), Diseno.rayas),
  Equipo(16, 'Espanyol', 'ESP', Color(0xFF007FC8), Color(0xFFFAFAFA), Diseno.rayas),
  Equipo(17, 'Alavés', 'ALA', Color(0xFF0055A5), Color(0xFFFAFAFA), Diseno.rayas),
  Equipo(18, 'Levante', 'LEV', Color(0xFFB4053F), Color(0xFF004F9F), Diseno.rayas),
  Equipo(19, 'Elche', 'ELC', Color(0xFFFAFAFA), Color(0xFF05642C), Diseno.franja),
  Equipo(20, 'Real Oviedo', 'OVI', Color(0xFF0D4C92), Color(0xFFFAFAFA)),
];

final Map<int, Equipo> equipoPorId = {for (final e in equipos) e.id: e};
