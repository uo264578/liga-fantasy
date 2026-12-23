import 'cuenta.dart';
import 'package:material_ui/material_ui.dart';

import '../estado/partida.dart';
import '../main.dart';
import 'bienvenida.dart';

class PantallaClasificacion extends StatelessWidget {
  const PantallaClasificacion(this.partida, {super.key});
  final Partida partida;

  @override
  Widget build(BuildContext context) {
    final tabla = partida.tabla;
    const cab = TextStyle(fontFamily: 'Lilita', fontSize: 14, color: Colors.white60);
    Widget celda(String t, {double ancho = 34, TextStyle? estilo}) =>
        SizedBox(width: ancho, child: Text(t, textAlign: TextAlign.center, style: estilo));

    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
      Row(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text('Clasificación', overflow: TextOverflow.ellipsis, style: titulo.copyWith(fontSize: 26)),
          ),
        ),
        PopupMenuButton<String>(
          onSelected: (_) => _confirmarReinicio(context),
          itemBuilder: (_) => const [PopupMenuItem(value: 'r', child: Text('Empezar liga nueva'))],
        ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Text(
            '${partida.esOnline ? 'Liga online «${partida.online!.nombre}» · código ${partida.online!.codigo}. ' : 'Liga con 9 amigos de prueba (eligen su 11 al azar) y puntos de los partidos reales. '}'
            'Victoria ${Partida.config.puntosVictoria}, empate ${Partida.config.puntosEmpate}, '
            'derrota ${Partida.config.puntosDerrota}; cada punto da ${Partida.config.millonesPorPuntoLiga} M.',
            style: const TextStyle(color: Colors.white60)),
      ),
      if (partida.esOnline) Padding(padding: const EdgeInsets.only(bottom: 12), child: CajaCuenta(partida)),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(children: [
          celda('#', ancho: 26, estilo: cab),
          const Expanded(child: Text('Jugador', style: cab)),
          celda('PJ', estilo: cab),
          celda('G', ancho: 26, estilo: cab),
          celda('E', ancho: 26, estilo: cab),
          celda('P', ancho: 26, estilo: cab),
          celda('PF', ancho: 40, estilo: cab),
          celda('Pts', ancho: 38, estilo: cab),
          celda('M', ancho: 42, estilo: cab),
        ]),
      ),
      for (var i = 0; i < tabla.length; i++)
        Builder(builder: (context) {
          final f = tabla[i];
          final soyYo = f.participante == partida.yo;
          return Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: soyYo ? colorOro.withValues(alpha: 0.18) : colorPanel,
              borderRadius: BorderRadius.circular(10),
              border: soyYo ? Border.all(color: colorOro) : null,
            ),
            child: Row(children: [
              celda('${i + 1}', ancho: 26, estilo: titulo.copyWith(fontSize: 16, color: i < 3 ? colorOro : Colors.white)),
              Expanded(child: Text(f.participante, style: titulo.copyWith(fontSize: 17))),
              celda('${f.jugados}'),
              celda('${f.ganados}', ancho: 26),
              celda('${f.empatados}', ancho: 26),
              celda('${f.perdidos}', ancho: 26),
              celda('${f.puntosFantasyAFavor}', ancho: 40),
              celda('${f.puntos}', ancho: 38, estilo: titulo.copyWith(fontSize: 18, color: colorOro)),
              celda('${partida.presupuesto(f.participante)}', ancho: 42, estilo: const TextStyle(color: Colors.white70)),
            ]),
          );
        }),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('PF = puntos fantasy a favor (desempate) · M = presupuesto para la próxima jornada',
            style: TextStyle(color: Colors.white38, fontSize: 12)),
      ),
    ]);
  }

  void _confirmarReinicio(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Empezar una liga nueva?'),
        content: Text(partida.esOnline
            ? 'Dejarás de ver la liga online en este móvil (los demás seguirán jugándola). Tu progreso de esta liga se borra.'
            : 'Se borran los resultados, el álbum y tu alineación.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => Bienvenida(partida, alTerminar: () => Navigator.pop(context))));
            },
            child: const Text('Sí'),
          ),
        ],
      ),
    );
  }
}
