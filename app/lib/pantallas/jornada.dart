import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../datos/equipos.dart';
import '../estado/partida.dart';
import '../main.dart';
import 'comun.dart';

class PantallaJornada extends StatelessWidget {
  const PantallaJornada(this.partida, {super.key, required this.irAAlineacion});
  final Partida partida;
  final VoidCallback irAAlineacion;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final mio = p.jugada ? p.resultadosDe(p.jornada).firstWhere((r) => r.local == Partida.yo || r.visitante == Partida.yo) : null;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      Cabecera(p, mostrarPresupuesto: false),
      _Marcador(p, mio),
      const SizedBox(height: 12),
      if (!p.jugada)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              p.errores.isEmpty
                  ? 'Tu 11 está listo. Cuando haya datos reales, los puntos llegarán solos al acabar los partidos. '
                      'De momento puedes simular la jornada.'
                  : 'Antes de jugar tienes que completar tu 11 en la pestaña Alineación.',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            if (p.errores.isEmpty)
              FilledButton.icon(
                onPressed: p.jugarJornada,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Jugar jornada (simulación)'),
              )
            else
              OutlinedButton(onPressed: irAAlineacion, child: const Text('Ir a la alineación')),
          ]),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.icon(
            onPressed: p.siguienteJornada,
            icon: const Icon(Icons.skip_next),
            label: Text('Siguiente jornada (${p.jornada + 1})'),
          ),
        ),
        if (p.nuevosCromos.isNotEmpty) _NovedadesAlbum(p),
        _Titulo('Tu 11'),
        ..._puntosDe(context, p, Partida.yo),
        _Titulo('El 11 de ${p.rival}'),
        ..._puntosDe(context, p, p.rival),
      ],
      _Titulo(p.jugada ? 'Resto de enfrentamientos' : 'Enfrentamientos de la jornada'),
      for (final e in p.jornadaActual.emparejamientos)
        if (!e.incluye(Partida.yo)) _FilaEnfrentamiento(p, e),
      if (p.ultima != null) ...[
        _Titulo('LaLiga (resultados simulados)'),
        for (final r in p.ultima!.partidos)
          ListTile(
            dense: true,
            title: Row(children: [
              Expanded(child: Text(equipoPorId[r.localId]!.nombre, textAlign: TextAlign.right)),
              Container(
                width: 64,
                alignment: Alignment.center,
                child: Text('${r.golesLocal} - ${r.golesVisitante}', style: titulo.copyWith(fontSize: 17)),
              ),
              Expanded(child: Text(equipoPorId[r.visitanteId]!.nombre)),
            ]),
          ),
      ],
    ]);
  }

  List<Widget> _puntosDe(BuildContext context, Partida p, String participante) {
    final jugadores = [...p.alineacionDe(participante)]
      ..sort((a, b) => (p.puntosDe(b) ?? 0).compareTo(p.puntosDe(a) ?? 0));
    return [
      for (final j in jugadores)
        FilaJugador(
          j,
          onTap: () => verCarta(context, j, desglose: p.ultima?.puntos[j.id], jugo: p.ultima?.puntos[j.id] != null),
          derecha: _Puntos(p.puntosDe(j) ?? 0),
        ),
    ];
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(texto, style: titulo.copyWith(fontSize: 20, color: colorOro)),
      );
}

class _Puntos extends StatelessWidget {
  const _Puntos(this.puntos);
  final int puntos;
  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        padding: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: puntos > 0 ? colorVerde : puntos < 0 ? colorRojo : Colors.white24,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text('$puntos', style: titulo.copyWith(fontSize: 18)),
      );
}

class _Marcador extends StatelessWidget {
  const _Marcador(this.partida, this.resultado);
  final Partida partida;
  final ResultadoGuardado? resultado;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final e = p.miEnfrentamiento;
    final r = resultado;
    String? veredicto;
    Color color = colorPanel;
    if (r != null) {
      final mios = r.local == Partida.yo ? r.puntosLocal : r.puntosVisitante;
      final suyos = r.local == Partida.yo ? r.puntosVisitante : r.puntosLocal;
      final cfg = Partida.config;
      final (texto, pts, c) = mios > suyos
          ? ('¡Victoria!', cfg.puntosVictoria, colorVerde)
          : mios == suyos
              ? ('Empate', cfg.puntosEmpate, colorOro)
              : ('Derrota', cfg.puntosDerrota, colorRojo);
      veredicto = '$texto  +$pts puntos · +${pts * cfg.millonesPorPuntoLiga} M';
      color = c;
    }
    Widget lado(String nombre, int? puntos) => Expanded(
          child: Column(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: nombre == Partida.yo ? colorOro : Colors.white24,
              child: Text(nombre.characters.first,
                  style: titulo.copyWith(fontSize: 26, color: nombre == Partida.yo ? colorFondo : Colors.white)),
            ),
            const SizedBox(height: 6),
            Text(nombre, style: titulo.copyWith(fontSize: 20)),
            Text('${p.presupuesto(nombre)} M', style: const TextStyle(color: Colors.white60)),
          ]),
        );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorPanel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: r == null ? Colors.white12 : color, width: 2),
      ),
      child: Column(children: [
        Row(children: [
          lado(e.local, r?.puntosLocal),
          Text(r == null ? 'VS' : '${r.puntosLocal} - ${r.puntosVisitante}',
              style: titulo.copyWith(fontSize: r == null ? 34 : 40, color: r == null ? Colors.white54 : Colors.white)),
          lado(e.visitante, r?.puntosVisitante),
        ]),
        if (veredicto != null) ...[
          const SizedBox(height: 10),
          Text(veredicto, style: titulo.copyWith(fontSize: 18, color: color)),
        ],
      ]),
    );
  }
}

class _FilaEnfrentamiento extends StatelessWidget {
  const _FilaEnfrentamiento(this.partida, this.e);
  final Partida partida;
  final Emparejamiento e;

  @override
  Widget build(BuildContext context) {
    final r = partida.resultadosDe(partida.jornada).where((x) => x.local == e.local && x.visitante == e.visitante).firstOrNull;
    return ListTile(
      dense: true,
      title: Row(children: [
        Expanded(child: Text(e.local, textAlign: TextAlign.right, style: titulo.copyWith(fontSize: 17))),
        Container(
          width: 72,
          alignment: Alignment.center,
          child: Text(r == null ? 'vs' : '${r.puntosLocal} - ${r.puntosVisitante}',
              style: titulo.copyWith(fontSize: 17, color: r == null ? Colors.white54 : colorOro)),
        ),
        Expanded(child: Text(e.visitante, style: titulo.copyWith(fontSize: 17))),
      ]),
    );
  }
}

class _NovedadesAlbum extends StatelessWidget {
  const _NovedadesAlbum(this.partida);
  final Partida partida;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final reglas = Partida.reglasAlbum;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorOro.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorOro.withValues(alpha: 0.7)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.collections_bookmark, color: colorOro),
          const SizedBox(width: 8),
          Expanded(
            child: Text('+${p.nuevosCromos.length} cromos nuevos en tu álbum',
                style: titulo.copyWith(fontSize: 17, color: colorOro)),
          ),
        ]),
        for (final id in p.equiposCompletadosAhora)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('¡Has completado ${equipoPorId[id]!.nombre}! +${reglas.millonesPorEquipo} M para siempre',
                style: titulo.copyWith(fontSize: 15, color: colorVerde)),
          ),
        if (p.albumCompletadoAhora)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('¡ÁLBUM COMPLETO! +${reglas.millonesAlbumCompleto} M',
                style: titulo.copyWith(fontSize: 17, color: colorVerde)),
          ),
      ]),
    );
  }
}
