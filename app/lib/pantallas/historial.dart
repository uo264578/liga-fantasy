import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../estado/partida.dart';
import '../main.dart';
import 'comun.dart';

/// Lista de las jornadas ya jugadas con tu resultado.
class PantallaHistorial extends StatelessWidget {
  const PantallaHistorial(this.partida, {super.key});
  final Partida partida;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Resultados', style: titulo.copyWith(fontSize: 22))),
        body: ListenableBuilder(
          listenable: partida,
          builder: (context, _) {
            final jornadas = partida.jornadasJugadas;
            if (jornadas.isEmpty) {
              return const Center(child: Text('Todavía no se ha jugado ninguna jornada.'));
            }
            return ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
              for (final n in jornadas) _FilaJornada(partida, n),
            ]);
          },
        ),
      );
}

class _FilaJornada extends StatelessWidget {
  const _FilaJornada(this.partida, this.n);
  final Partida partida;
  final int n;

  @override
  Widget build(BuildContext context) {
    final r = partida.resultadosDe(n).where((x) => x.emparejamiento.incluye(partida.yo)).firstOrNull;
    final e = r?.emparejamiento;
    final (texto, color) = switch (r) {
      null => ('', Colors.white54),
      _ when r.pendiente => ('Pendiente', Colors.white54),
      _ => switch (_misPuntos(r).compareTo(_susPuntos(r))) {
          1 => ('Victoria', colorVerde),
          0 => ('Empate', colorOro),
          _ => ('Derrota', colorRojo),
        },
    };
    return Card(
      color: colorPanel,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => PantallaDetalleJornada(partida, n))),
        title: Text('Jornada $n${n == partida.jornada ? ' (actual)' : ''}', style: titulo.copyWith(fontSize: 18)),
        subtitle: Text(e == null
            ? 'LaLiga J${partida.laLigaDe(n)}'
            : 'LaLiga J${partida.laLigaDe(n)} · ${e.local} ${r!.puntosLocal} - ${r.puntosVisitante} ${e.visitante}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(texto, style: titulo.copyWith(fontSize: 16, color: color)),
          const Icon(Icons.chevron_right),
        ]),
      ),
    );
  }

  int _misPuntos(ResultadoEnfrentamiento r) =>
      r.emparejamiento.local == partida.yo ? r.puntosLocal : r.puntosVisitante;
  int _susPuntos(ResultadoEnfrentamiento r) =>
      r.emparejamiento.local == partida.yo ? r.puntosVisitante : r.puntosLocal;
}

/// Todos los enfrentamientos de una jornada con los 11 y los puntos.
class PantallaDetalleJornada extends StatelessWidget {
  const PantallaDetalleJornada(this.partida, this.n, {super.key});
  final Partida partida;
  final int n;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text('Jornada $n · LaLiga J${partida.laLigaDe(n)}', style: titulo.copyWith(fontSize: 20)),
        ),
        body: ListenableBuilder(
          listenable: partida,
          builder: (context, _) {
            final resultados = [...partida.resultadosDe(n)]
              ..sort((a, b) => (b.emparejamiento.incluye(partida.yo) ? 1 : 0)
                  .compareTo(a.emparejamiento.incluye(partida.yo) ? 1 : 0));
            final descansa = partida.calendario?.jornada(n).descansa;
            return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
              for (final r in resultados) EnfrentamientoDesplegable(partida, n, r),
              if (descansa != null)
                Padding(padding: const EdgeInsets.all(12), child: Text('Descansa: $descansa')),
            ]);
          },
        ),
      );
}

/// Un enfrentamiento que se despliega para ver los dos 11 con sus puntos.
class EnfrentamientoDesplegable extends StatelessWidget {
  const EnfrentamientoDesplegable(this.partida, this.n, this.resultado, {super.key});
  final Partida partida;
  final int n;
  final ResultadoEnfrentamiento resultado;

  @override
  Widget build(BuildContext context) {
    final r = resultado;
    final e = r.emparejamiento;
    final mio = e.incluye(partida.yo);
    return Card(
      color: mio ? colorOro.withValues(alpha: 0.12) : colorPanel,
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: mio,
        title: Row(children: [
          Expanded(child: Text(e.local, textAlign: TextAlign.right, style: titulo.copyWith(fontSize: 17))),
          SizedBox(
            width: 84,
            child: Text('${r.puntosLocal} - ${r.puntosVisitante}',
                textAlign: TextAlign.center,
                style: titulo.copyWith(fontSize: 18, color: r.pendiente ? Colors.white54 : colorOro)),
          ),
          Expanded(child: Text(e.visitante, style: titulo.copyWith(fontSize: 17))),
        ]),
        subtitle: r.pendiente
            ? const Text('Pendiente: faltan partidos por jugarse', textAlign: TextAlign.center)
            : null,
        children: [
          _Once(partida, n, e.local),
          _Once(partida, n, e.visitante),
        ],
      ),
    );
  }
}

class _Once extends StatelessWidget {
  const _Once(this.partida, this.n, this.participante);
  final Partida partida;
  final int n;
  final String participante;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final once = [...p.alineacionDe(participante, n)]
      ..sort((a, b) => (p.puntosJugadorEn(n, b) ?? -99).compareTo(p.puntosJugadorEn(n, a) ?? -99));
    final formacion = formacionDe(once);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Text(
          '${participante == partida.yo ? 'Tu 11' : 'El 11 de $participante'}'
          '${formacion == null ? '' : ' · ${formacion.nombre}'} · ${costeAlineacion(once)} M',
          style: titulo.copyWith(fontSize: 16, color: colorOro),
        ),
      ),
      if (once.isEmpty)
        const Padding(padding: EdgeInsets.all(16), child: Text('No hizo alineación: 0 puntos.'))
      else
        for (final j in once)
          FilaJugador(
            j,
            onTap: () {
              final d = p.desgloseEn(n, j);
              final pts = p.puntosJugadorEn(n, j);
              verCarta(context, j, desglose: d, jugo: d != null, pendiente: pts == null, enJuego: p.enJuegoEn(n, j));
            },
            derecha: CajaPuntos(p.puntosJugadorEn(n, j), enJuego: p.enJuegoEn(n, j)),
          ),
    ]);
  }
}
