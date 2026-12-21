import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../datos/equipos.dart';
import '../datos/jugadores.dart';
import '../estado/partida.dart';
import '../main.dart';
import '../widgets/carta.dart';
import 'comun.dart';

class PantallaAlbum extends StatelessWidget {
  const PantallaAlbum(this.partida, {super.key});
  final Partida partida;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final estado = p.estadoAlbum(Partida.yo);
    final tengo = p.album[Partida.yo]?.length ?? 0;
    final reglas = Partida.reglasAlbum;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Álbum', style: titulo.copyWith(fontSize: 26)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(colors: [Color(0xFF3A2C0B), Color(0xFF2A1D05)]),
                border: Border.all(color: colorOro.withValues(alpha: 0.6)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  _Dato('$tengo / ${catalogo.length}', 'Cromos'),
                  _Dato('${estado.equiposCompletos.length} / ${equipos.length}', 'Equipos completos'),
                  _Dato('+${estado.millonesExtra} M', 'Presupuesto extra'),
                ]),
                const SizedBox(height: 10),
                Text(
                  'Cada jugador que alineas en una jornada se queda en tu álbum. '
                  'Con ${reglas.cromosPorEquipo} cromos de un equipo (o todos, si en el juego tiene menos) '
                  'ganas +${reglas.millonesPorEquipo} M para siempre. '
                  'Si completas todos los equipos: +${reglas.millonesAlbumCompleto} M más.',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ]),
            ),
          ]),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: 92,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          delegate: SliverChildBuilderDelegate(
            childCount: equipos.length,
            (context, i) {
              final e = equipos[i];
              final total = Partida.jugadoresPorEquipo[e.id]!.length;
              final necesarios = reglas.necesariosPara(total);
              final n = estado.conseguidosPorEquipo[e.id] ?? 0;
              final completo = estado.equiposCompletos.contains(e.id);
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => _PaginaEquipo(p, e)),
                ),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorPanel,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: completo ? colorOro : Colors.white12, width: completo ? 2 : 1),
                  ),
                  child: Row(children: [
                    Escudo(e, tamano: 40, borde: Colors.white70),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(e.nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo.copyWith(fontSize: 15)),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (n / necesarios).clamp(0.0, 1.0),
                              minHeight: 7,
                              backgroundColor: Colors.white12,
                              color: completo ? colorOro : colorVerde,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(completo ? 'Completo · +${reglas.millonesPorEquipo} M' : '$n / $necesarios',
                              style: TextStyle(fontSize: 12, color: completo ? colorOro : Colors.white60)),
                        ],
                      ),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.valor, this.etiqueta);
  final String valor;
  final String etiqueta;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(valor, style: titulo.copyWith(fontSize: 22, color: colorOro))),
          Text(etiqueta, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ]),
      );
}

class _PaginaEquipo extends StatelessWidget {
  const _PaginaEquipo(this.partida, this.equipo);
  final Partida partida;
  final Equipo equipo;

  @override
  Widget build(BuildContext context) {
    final jugadores = catalogo.where((j) => j.equipoId == equipo.id).toList()
      ..sort((a, b) => a.posicion.index != b.posicion.index
          ? a.posicion.index.compareTo(b.posicion.index)
          : b.precio.compareTo(a.precio));
    final tengo = jugadores.where((j) => partida.tengoCromo(j.id)).length;
    final necesarios = Partida.reglasAlbum.necesariosPara(jugadores.length);
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Escudo(equipo, tamano: 28, borde: Colors.white70),
          const SizedBox(width: 10),
          Expanded(child: Text(equipo.nombre, overflow: TextOverflow.ellipsis)),
          Text('$tengo / $necesarios', style: titulo.copyWith(fontSize: 20, color: colorOro)),
        ]),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 120,
          childAspectRatio: 100 / 138,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: jugadores.length,
        itemBuilder: (context, i) {
          final j = jugadores[i];
          return LayoutBuilder(
            builder: (context, c) => partida.tengoCromo(j.id)
                ? GestureDetector(onTap: () => verCarta(context, j), child: MiniCarta(j, ancho: c.maxWidth))
                : _CromoBloqueado(j, ancho: c.maxWidth),
          );
        },
      ),
    );
  }
}

/// Hueco del álbum de un cromo que todavía no tienes.
class _CromoBloqueado extends StatelessWidget {
  const _CromoBloqueado(this.jugador, {required this.ancho});
  final Jugador jugador;
  final double ancho;

  @override
  Widget build(BuildContext context) => Container(
        width: ancho,
        height: ancho * 1.38,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(ancho * 0.12),
          border: Border.all(color: Colors.white24, width: 1.5),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          Align(
            alignment: Alignment.topLeft,
            child: Text(jugador.posicion.abreviatura, style: titulo.copyWith(color: Colors.white38, fontSize: 13)),
          ),
          Expanded(child: Icon(Icons.lock_outline, color: Colors.white24, size: ancho * 0.32)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(jugador.nombre, style: titulo.copyWith(color: Colors.white54, fontSize: 14)),
          ),
          Text('${jugador.precio} M', style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ]),
      );
}
