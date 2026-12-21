import 'package:material_ui/material_ui.dart';

import '../datos/laliga.dart';
import '../estado/partida.dart';
import '../main.dart';
import 'comun.dart';
import 'online.dart';

/// Elegir cómo empieza la liga.
class Bienvenida extends StatelessWidget {
  const Bienvenida(this.partida, {super.key, this.alTerminar});
  final Partida partida;
  final VoidCallback? alTerminar;

  @override
  Widget build(BuildContext context) {
    final enCurso = datosLiga.jornadaEnCurso;
    var proxima = enCurso;
    if (datosLiga.inicioJornada(enCurso).isBefore(DateTime.now())) proxima++;
    final hayProxima = proxima <= datosLiga.jornadas.length;
    final jugadas = [for (var n = 1; n <= datosLiga.jornadas.length; n++) if (datosLiga.jornadaTerminada(n)) n].length;

    Widget opcion(IconData icono, String t, String d, VoidCallback? onTap) => Card(
          color: colorPanel,
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Icon(icono, color: colorOro, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t, style: titulo.copyWith(fontSize: 20)),
                    const SizedBox(height: 4),
                    Text(d, style: const TextStyle(color: Colors.white70)),
                  ]),
                ),
              ]),
            ),
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const SizedBox(height: 12),
          Text('Liga Fantasy', style: titulo.copyWith(fontSize: 38, color: colorOro)),
          Text('LaLiga ${datosLiga.temporada} · ${datosLiga.jugadores.length} jugadores',
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 24),
          Text('¿Cómo quieres empezar?', style: titulo.copyWith(fontSize: 22)),
          const SizedBox(height: 12),
          opcion(
            Icons.groups,
            'Liga online con amigos',
            hayProxima
                ? 'Crea una liga o únete con un código. Cada uno hace su 11 en su móvil y se juega en directo '
                    'desde la jornada $proxima.'
                : 'La temporada ya ha terminado.',
            hayProxima
                ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (c) => PantallaOnline(partida, alTerminar: () {
                          Navigator.of(c).pop();
                          alTerminar?.call();
                        })))
                : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text('O juega solo contra 9 amigos de prueba:', style: titulo.copyWith(fontSize: 17, color: Colors.white70)),
          ),
          opcion(
            Icons.replay,
            'Repetir la temporada',
            'Desde la jornada 1 con los partidos ya jugados ($jugadas jornadas). Puedes jugar todas seguidas.',
            () => _empezar(context, directo: false),
          ),
          opcion(
            Icons.sensors,
            'En directo',
            hayProxima
                ? 'Empieza en la jornada $proxima (${fechaCorta(datosLiga.inicioJornada(proxima))}). '
                    'Tu 11 se cierra solo cuando empieza el primer partido.'
                : 'La temporada ya ha terminado.',
            hayProxima ? () => _empezar(context, directo: true) : null,
          ),
          const SizedBox(height: 8),
          const Text(
            'Los jugadores, partidos y estadísticas son reales (fuente: ESPN). '
            'La nota de cada jugador la calcula el juego con sus estadísticas.',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ]),
      ),
    );
  }

  void _empezar(BuildContext context, {required bool directo}) {
    partida.empezar(enDirecto: directo);
    alTerminar?.call();
  }
}
