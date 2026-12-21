/// Álbum de cromos: cada jugador que alineas en una jornada jugada se
/// desbloquea en tu álbum. Completar equipos da presupuesto extra para siempre.
class ReglasAlbum {
  const ReglasAlbum({
    this.cromosPorEquipo = 15,
    this.millonesPorEquipo = 10,
    this.millonesAlbumCompleto = 50,
  });

  /// Cromos que hacen falta para completar un equipo. Si el equipo tiene
  /// menos jugadores en el juego, basta con tenerlos todos.
  final int cromosPorEquipo;
  final int millonesPorEquipo;
  final int millonesAlbumCompleto;

  int necesariosPara(int jugadoresDelEquipo) =>
      jugadoresDelEquipo < cromosPorEquipo ? jugadoresDelEquipo : cromosPorEquipo;

  EstadoAlbum estado(Set<int> desbloqueados, Map<int, List<int>> jugadoresPorEquipo) {
    final conseguidos = <int, int>{};
    final completos = <int>{};
    for (final MapEntry(key: equipo, value: jugadores) in jugadoresPorEquipo.entries) {
      final n = jugadores.where(desbloqueados.contains).length;
      conseguidos[equipo] = n;
      if (jugadores.isNotEmpty && n >= necesariosPara(jugadores.length)) completos.add(equipo);
    }
    final todo = jugadoresPorEquipo.isNotEmpty && completos.length == jugadoresPorEquipo.length;
    return EstadoAlbum(
      conseguidosPorEquipo: conseguidos,
      equiposCompletos: completos,
      albumCompleto: todo,
      millonesExtra: completos.length * millonesPorEquipo + (todo ? millonesAlbumCompleto : 0),
    );
  }
}

class EstadoAlbum {
  const EstadoAlbum({
    required this.conseguidosPorEquipo,
    required this.equiposCompletos,
    required this.albumCompleto,
    required this.millonesExtra,
  });

  final Map<int, int> conseguidosPorEquipo;
  final Set<int> equiposCompletos;
  final bool albumCompleto;

  /// Lo que suma el álbum al presupuesto de cada jornada.
  final int millonesExtra;
}
