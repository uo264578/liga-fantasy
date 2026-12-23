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
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(children: [
                Text('Jornada ${p.jornada}', style: titulo.copyWith(fontSize: 26)),
                const SizedBox(width: 8),
                if (!p.finTemporada)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(6)),
                    child: Text('LaLiga J${p.jornadaLaLiga}',
                        style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.person, size: 18, color: Colors.white70),
          const SizedBox(width: 4),
          Text('vs ${p.rival}', style: titulo.copyWith(fontSize: 20, color: colorOro)),
        ]),
        if (p.directo && p.cerrada && p.hayPartidosAhora)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('● En directo: los puntos se actualizan solos cada 2 minutos',
                style: TextStyle(fontSize: 12, color: colorVivo)),
          ),
        if (p.directo && !p.cerrada && p.cierre != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Puedes cambiar tu 11 hasta el ${fechaCorta(p.cierre!)}',
                style: const TextStyle(fontSize: 12, color: Colors.white60)),
          ),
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

const _dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

/// "sáb 20/12 21:00" en hora local.
String fechaCorta(DateTime f) {
  final l = f.toLocal();
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${_dias[l.weekday - 1]} ${l.day}/${l.month} ${dos(l.hour)}:${dos(l.minute)}';
}

/// Ventana con la carta grande y, si hay, el desglose de puntos.
Future<void> verCarta(BuildContext context, Jugador j,
    {DesglosePuntos? desglose, bool jugo = true, bool pendiente = false, bool enJuego = false}) {
  return showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CartaJugador(j, ancho: 260, puntos: pendiente ? null : desglose?.total ?? (jugo ? null : 0)),
          if (desglose != null || !jugo || pendiente) ...[
            const SizedBox(height: 12),
            Container(
              width: 260,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: colorPanel, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Puntos de la jornada', style: titulo.copyWith(fontSize: 18)),
                if (enJuego) const Text('● En juego: puntos provisionales', style: TextStyle(color: colorVivo)),
                const SizedBox(height: 6),
                if (pendiente)
                  const Text('Su partido todavía no ha terminado.')
                else if (desglose == null || desglose.conceptos.isEmpty)
                  Text(enJuego ? 'Todavía no ha jugado.' : 'No jugó: 0 puntos')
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

/// Color de lo que está pasando en directo.
const colorVivo = Color(0xFFFF5A5F);

/// Cajita con los puntos de un jugador ("–" si su partido no ha empezado).
/// Con [enJuego] lleva un borde y un punto rojos: son provisionales.
class CajaPuntos extends StatelessWidget {
  const CajaPuntos(this.valor, {super.key, this.enJuego = false});
  final int? valor;
  final bool enJuego;
  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        padding: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.center,
        foregroundDecoration: enJuego
            ? BoxDecoration(border: Border.all(color: colorVivo, width: 2), borderRadius: BorderRadius.circular(8))
            : null,
        decoration: BoxDecoration(
          color: valor == null
              ? Colors.white10
              : valor! > 0
                  ? colorVerde
                  : valor! < 0
                      ? colorRojo
                      : Colors.white24,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(valor == null ? '–' : '$valor', style: titulo.copyWith(fontSize: 18)),
      );
}

