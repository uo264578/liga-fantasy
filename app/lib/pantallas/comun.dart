import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../datos/equipos.dart';
import '../estado/partida.dart';
import '../main.dart';
import '../widgets/carta.dart';

/// Cabecera con la jornada, el rival y el presupuesto.
class Cabecera extends StatelessWidget {
  const Cabecera(this.partida, {super.key, this.mostrarPresupuesto = true});
  final Partida partida;
  final bool mostrarPresupuesto;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final gastado = p.gastado, total = p.miPresupuesto;
    final pasado = gastado > total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Jornada ${p.jornada}', style: titulo.copyWith(fontSize: 26)),
          const Spacer(),
          const Icon(Icons.person, size: 18, color: Colors.white70),
          const SizedBox(width: 4),
          Flexible(
            child: Text('vs ${p.rival}',
                overflow: TextOverflow.ellipsis, style: titulo.copyWith(fontSize: 20, color: colorOro)),
          ),
        ]),
        if (mostrarPresupuesto) ...[
          const SizedBox(height: 8),
          Row(children: [
            Text('Presupuesto', style: titulo.copyWith(fontSize: 15, color: Colors.white70)),
            const Spacer(),
            Text('$gastado / $total M',
                style: titulo.copyWith(fontSize: 16, color: pasado ? colorRojo : Colors.white)),
          ]),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (gastado / total).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: Colors.white12,
              color: pasado ? colorRojo : colorOro,
            ),
          ),
        ],
      ]),
    );
  }
}

/// Fila de jugador para listas (selector, resultados…).
class FilaJugador extends StatelessWidget {
  const FilaJugador(this.jugador, {super.key, this.derecha, this.onTap, this.apagado = false});
  final Jugador jugador;
  final Widget? derecha;
  final VoidCallback? onTap;
  final bool apagado;

  @override
  Widget build(BuildContext context) {
    final equipo = equipoPorId[jugador.equipoId]!;
    return Opacity(
      opacity: apagado ? 0.4 : 1,
      child: ListTile(
        onTap: onTap,
        leading: MiniCarta(jugador, ancho: 38),
        title: Text(jugador.nombre, style: titulo.copyWith(fontSize: 17)),
        subtitle: Row(children: [
          Escudo(equipo, tamano: 14, conSiglas: false, borde: Colors.white70),
          const SizedBox(width: 6),
          Flexible(child: Text('${jugador.posicion.nombre} · ${equipo.nombre}', overflow: TextOverflow.ellipsis)),
        ]),
        trailing: derecha,
      ),
    );
  }
}

/// Ventana con la carta grande y, si hay, el desglose de puntos.
Future<void> verCarta(BuildContext context, Jugador j, {DesglosePuntos? desglose, bool jugo = true}) {
  return showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CartaJugador(j, ancho: 260, puntos: desglose?.total ?? (jugo ? null : 0)),
          if (desglose != null || !jugo) ...[
            const SizedBox(height: 12),
            Container(
              width: 260,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: colorPanel, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Puntos de la jornada', style: titulo.copyWith(fontSize: 18)),
                const SizedBox(height: 6),
                if (desglose == null || desglose.conceptos.isEmpty)
                  const Text('No jugó: 0 puntos')
                else
                  for (final c in desglose.conceptos)
                    Row(children: [
                      Expanded(child: Text(c.nombre)),
                      Text('${c.puntos > 0 ? '+' : ''}${c.puntos}',
                          style: titulo.copyWith(color: c.puntos >= 0 ? colorVerde : colorRojo)),
                    ]),
              ]),
            ),
          ],
        ]),
      ),
    ),
  );
}
