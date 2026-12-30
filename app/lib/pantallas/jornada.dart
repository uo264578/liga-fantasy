import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../datos/equipos.dart';
import '../datos/laliga.dart';
import '../estado/partida.dart';
import '../main.dart';
import 'comun.dart';
import 'fotos.dart';
import 'historial.dart';

class PantallaJornada extends StatefulWidget {
  const PantallaJornada(this.partida, {super.key, required this.irAAlineacion});
  final Partida partida;
  final VoidCallback irAAlineacion;

  @override
  State<PantallaJornada> createState() => _PantallaJornadaState();
}

class _PantallaJornadaState extends State<PantallaJornada> {
  String? progreso;

  Future<void> _actualizar() async {
    setState(() => progreso = 'Conectando…');
    try {
      await actualizarDatosLiga(progreso: (t) => mounted ? setState(() => progreso = t) : null);
      widget.partida.datosActualizados();
      if (widget.partida.esOnline) {
        if (mounted) setState(() => progreso = 'Liga online…');
        await widget.partida.sincronizar();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Datos de LaLiga actualizados')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo actualizar: $e')));
      }
    } finally {
      if (mounted) setState(() => progreso = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.partida;
    if (p.finTemporada) {
      return ListView(children: [
        Cabecera(p, mostrarPresupuesto: false),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('¡Se acabó la temporada! Mira la clasificación final.'),
        ),
      ]);
    }
    final mio = p.miResultado;
    final partidos = datosLiga.jornadas[p.jornadaLaLiga - 1];
    final terminados = partidos.where((x) => x.estado == EstadoPartidoReal.terminado).length;
    return RefreshIndicator(
      onRefresh: _actualizar,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Cabecera(p, mostrarPresupuesto: false),
        if (p.esOnline) BannerFotoSemana(p),
        if (p.miEnfrentamiento != null)
          _Marcador(p, mio)
        else
          _Info(Icons.event_seat,
              p.participantes.length < 2
                  ? 'Todavía estás solo en esta liga: cuando entre alguien más tendrás rival.'
                  : 'Esta jornada descansas (sois impares): no juegas, ni ganas ni pierdes.'),
        if (p.rivalProvisional)
          const _Info(Icons.hourglass_top,
              'Liga pública: hasta que empiece la jornada puede entrar más gente, así que tu rival todavía puede cambiar.'),
        const SizedBox(height: 12),
        if (!p.cerrada)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                p.guardada == null
                    ? 'Todavía no has guardado tu 11. Hazlo en la pestaña Alineación antes de que empiece la jornada '
                        '(si no, sumarás 0 puntos).'
                    : p.hayCambios
                        ? 'Tienes cambios sin guardar en la alineación: si empieza la jornada se jugará el 11 guardado.'
                        : 'Tu 11 está guardado. Puedes cambiarlo hasta que empiece la jornada.',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 6),
              Text(
                p.directo
                    ? 'La jornada empieza sola el ${fechaCorta(p.cierre!)}: entonces se fijan los 11, '
                        'se descubren los de los demás y los tuyos pasan al álbum.'
                    : 'Al jugar la jornada se fijan los 11, se descubren los de los demás y los tuyos pasan al álbum.',
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
              const SizedBox(height: 12),
              if (p.guardada == null || p.hayCambios)
                OutlinedButton(onPressed: widget.irAAlineacion, child: const Text('Ir a la alineación')),
              if (!p.directo && p.guardada != null) ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: p.empezarJornada,
                  icon: const Icon(Icons.sports_soccer),
                  label: const Text('Jugar jornada'),
                ),
              ],
            ]),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (p.puedeAvanzar)
                FilledButton.icon(
                  onPressed: p.siguienteJornada,
                  icon: const Icon(Icons.skip_next),
                  label: Text('Siguiente jornada (${p.jornada + 1})'),
                )
              else
                _Info(Icons.schedule,
                    'Faltan partidos de LaLiga por jugarse ($terminados de ${partidos.length} terminados). '
                    'Actualiza los datos cuando acaben.'),
            ]),
          ),
        if (p.pendientes > 0)
          _Info(Icons.event_busy,
              '${p.pendientes} enfrentamiento(s) de jornadas anteriores siguen pendientes por partidos aplazados.'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: OutlinedButton.icon(
            onPressed: progreso == null ? _actualizar : null,
            icon: progreso == null
                ? const Icon(Icons.sync)
                : const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            label: Text(progreso ?? 'Actualizar datos de LaLiga'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text('Datos actualizados ${fechaCorta(datosLiga.generado)}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.white38)),
        ),
        if (p.jornadasJugadas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PantallaHistorial(p))),
              icon: const Icon(Icons.history),
              label: const Text('Resultados y alineaciones anteriores'),
            ),
          ),
        if (p.cerrada) ...[
          if (p.nuevosCromos.isNotEmpty) _NovedadesAlbum(p),
          _Titulo('Tu 11'),
          ..._puntosDe(context, p, p.yo),
          if (p.rival case final rival?) ...[
            _Titulo('El 11 de $rival'),
            ..._puntosDe(context, p, rival),
          ],
        ],
        _Titulo(p.cerrada ? 'Resto de enfrentamientos' : 'Enfrentamientos de la jornada'),
        if (p.cerrada)
          for (final r in p.resultadosDe(p.jornada))
            if (!r.emparejamiento.incluye(p.yo))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: EnfrentamientoDesplegable(p, p.jornada, r),
              ),
        if (!p.cerrada)
          for (final e in p.jornadaActual?.emparejamientos ?? const <Emparejamiento>[])
            if (!e.incluye(p.yo)) _FilaEnfrentamiento(p, e),
        _Titulo('Partidos de LaLiga · jornada ${p.jornadaLaLiga}'),
        for (final r in partidos) _FilaPartido(r),
      ]),
    );
  }

  List<Widget> _puntosDe(BuildContext context, Partida p, String participante) {
    final jugadores = p.alineacionDe(participante);
    if (jugadores.isEmpty) {
      return [const Padding(padding: EdgeInsets.all(16), child: Text('No hizo alineación: 0 puntos.'))];
    }
    final ordenados = [...jugadores]
      ..sort((a, b) => (p.puntosJugador(b) ?? -99).compareTo(p.puntosJugador(a) ?? -99));
    return [
      for (final j in ordenados)
        FilaJugador(
          j,
          onTap: () {
            final d = p.desgloseJugador(j);
            verCarta(context, j,
                desglose: d, jugo: d != null, pendiente: p.puntosJugador(j) == null, enJuego: p.enJuego(j));
          },
          derecha: CajaPuntos(p.puntosJugador(j), enJuego: p.enJuego(j)),
        ),
    ];
  }
}

class _Info extends StatelessWidget {
  const _Info(this.icono, this.texto);
  final IconData icono;
  final String texto;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          Icon(icono, color: Colors.white70, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: const TextStyle(color: Colors.white70))),
        ]),
      );
}

class _FilaPartido extends StatelessWidget {
  const _FilaPartido(this.partido);
  final PartidoLiga partido;

  @override
  Widget build(BuildContext context) {
    final r = partido;
    final centro = switch (r.estado) {
      EstadoPartidoReal.terminado => '${r.golesLocal} - ${r.golesVisitante}',
      EstadoPartidoReal.enJuego => '${r.golesLocal} - ${r.golesVisitante}\n● ${r.minuto ?? ''}\'',
      EstadoPartidoReal.aplazado => 'Aplazado',
      EstadoPartidoReal.porJugar => fechaCorta(r.fecha),
    };
    return ListTile(
      dense: true,
      title: Row(children: [
        Expanded(child: Text(equipoPorId[r.localId]?.nombre ?? '?', textAlign: TextAlign.right)),
        Container(
          width: 96,
          alignment: Alignment.center,
          child: Text(centro,
              textAlign: TextAlign.center,
              style: r.estado == EstadoPartidoReal.terminado
                  ? titulo.copyWith(fontSize: 17)
                  : TextStyle(
                      fontSize: 12,
                      color: r.estado == EstadoPartidoReal.enJuego ? colorVivo : Colors.white60)),
        ),
        Expanded(child: Text(equipoPorId[r.visitanteId]?.nombre ?? '?')),
      ]),
    );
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

class _Marcador extends StatelessWidget {
  const _Marcador(this.partida, this.resultado);
  final Partida partida;
  final ResultadoEnfrentamiento? resultado;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final e = p.miEnfrentamiento!;
    final r = resultado;
    String? veredicto;
    Color color = colorPanel;
    if (r != null) {
      final mios = e.local == p.yo ? r.puntosLocal : r.puntosVisitante;
      final suyos = e.local == p.yo ? r.puntosVisitante : r.puntosLocal;
      final cfg = Partida.config;
      if (r.pendiente) {
        veredicto = 'En juego: faltan partidos por terminar';
        color = Colors.white54;
      } else {
        final (texto, pts, c) = mios > suyos
            ? ('¡Victoria!', cfg.puntosVictoria, colorVerde)
            : mios == suyos
                ? ('Empate', cfg.puntosEmpate, colorOro)
                : ('Derrota', cfg.puntosDerrota, colorRojo);
        veredicto = '$texto  +$pts puntos · +${pts * cfg.millonesPorPuntoLiga} M';
        color = c;
      }
    }
    Widget lado(String nombre) => Expanded(
          child: Column(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: nombre == p.yo ? colorOro : Colors.white24,
              child: Text(nombre.characters.first,
                  style: titulo.copyWith(fontSize: 26, color: nombre == p.yo ? colorFondo : Colors.white)),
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
          lado(e.local),
          Text(r == null ? 'VS' : '${r.puntosLocal} - ${r.puntosVisitante}',
              style: titulo.copyWith(fontSize: r == null ? 34 : 40, color: r == null ? Colors.white54 : Colors.white)),
          lado(e.visitante),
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
    final r = partida
        .resultadosDe(partida.jornada)
        .where((x) => x.emparejamiento.local == e.local && x.emparejamiento.visitante == e.visitante)
        .firstOrNull;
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
