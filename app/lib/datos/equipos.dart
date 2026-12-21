import 'dart:ui';

import 'package:motor/motor.dart';

/// Cómo se dibuja la camiseta.
enum Diseno { lisa, rayas, franja }

/// Un club de LaLiga. Sin escudo oficial: se dibuja uno propio con sus
/// colores y sus siglas.
class Equipo {
  const Equipo(this.id, this.nombre, this.siglas, this.color, this.color2, [this.diseno = Diseno.lisa]);

  final int id;
  final String nombre;
  final String siglas;
  final Color color;
  final Color color2;
  final Diseno diseno;
}

/// Colores y diseño de camiseta de cada club (por siglas de ESPN). Si un
/// club no está aquí se usan los colores que da ESPN.
const _estilos = <String, (Color, Color, Diseno)>{
  'RMA': (Color(0xFFFAFAFA), Color(0xFF6B3FA0), Diseno.lisa),
  'BAR': (Color(0xFFA50044), Color(0xFF004D98), Diseno.rayas),
  'ATM': (Color(0xFFCB3524), Color(0xFFFAFAFA), Diseno.rayas),
  'ATH': (Color(0xFFEE2523), Color(0xFFFAFAFA), Diseno.rayas),
  'VIL': (Color(0xFFFFE04D), Color(0xFF005187), Diseno.lisa),
  'BET': (Color(0xFF00954C), Color(0xFFFAFAFA), Diseno.rayas),
  'RSO': (Color(0xFF0067B1), Color(0xFFFAFAFA), Diseno.rayas),
  'SEV': (Color(0xFFFAFAFA), Color(0xFFD71920), Diseno.lisa),
  'VAL': (Color(0xFFFAFAFA), Color(0xFF1A1A1A), Diseno.lisa),
  'CEL': (Color(0xFF8AC3EE), Color(0xFFFAFAFA), Diseno.lisa),
  'OSA': (Color(0xFFD91A21), Color(0xFF0A346F), Diseno.lisa),
  'MLL': (Color(0xFFE20613), Color(0xFF1A1A1A), Diseno.lisa),
  'RAY': (Color(0xFFFAFAFA), Color(0xFFE53027), Diseno.franja),
  'GET': (Color(0xFF005999), Color(0xFFFAFAFA), Diseno.lisa),
  'GIR': (Color(0xFFCD2534), Color(0xFFFAFAFA), Diseno.rayas),
  'ESP': (Color(0xFF007FC8), Color(0xFFFAFAFA), Diseno.rayas),
  'ALA': (Color(0xFF0055A5), Color(0xFFFAFAFA), Diseno.rayas),
  'LEV': (Color(0xFFB4053F), Color(0xFF004F9F), Diseno.rayas),
  'ELC': (Color(0xFFFAFAFA), Color(0xFF05642C), Diseno.franja),
  'OVI': (Color(0xFF0D4C92), Color(0xFFFAFAFA), Diseno.lisa),
  'DEP': (Color(0xFF1D5EAE), Color(0xFFFAFAFA), Diseno.rayas),
  'MCF': (Color(0xFF7EC8E3), Color(0xFFFAFAFA), Diseno.rayas),
  'RAC': (Color(0xFFFAFAFA), Color(0xFF00843D), Diseno.lisa),
};

Color _hex(String? h, Color otro) {
  final v = int.tryParse((h ?? '').replaceAll('#', ''), radix: 16);
  return v == null ? otro : Color(0xFF000000 | v);
}

Equipo equipoDe(EquipoLiga e) {
  final estilo = _estilos[e.siglas];
  return Equipo(
    e.id,
    e.nombre,
    e.siglas,
    estilo?.$1 ?? _hex(e.color, const Color(0xFFFAFAFA)),
    estilo?.$2 ?? _hex(e.color2, const Color(0xFF333333)),
    estilo?.$3 ?? Diseno.lisa,
  );
}

/// Equipos de la temporada (se rellenan al cargar los datos).
List<Equipo> equipos = [];
Map<int, Equipo> equipoPorId = {};
