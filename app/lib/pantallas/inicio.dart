import 'package:material_ui/material_ui.dart';

import '../datos/laliga.dart';
import '../estado/mis_ligas.dart';
import '../estado/partida.dart';
import '../main.dart';
import 'comun.dart';
import 'cuenta.dart';
import 'fotos.dart';
import 'liga.dart';
import 'normas.dart';
import 'online.dart';

/// Pantalla de inicio: tus ligas, la foto de la semana de cada una y los
/// modos para empezar otra.
class PantallaInicio extends StatefulWidget {
  const PantallaInicio(this.misLigas, {super.key});
  final MisLigas misLigas;

  @override
  State<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<PantallaInicio> {
  @override
  void initState() {
    super.initState();
    _cargarFotos();
  }

  void _cargarFotos() {
    for (final p in widget.misLigas.ligas) {
      if (p.esOnline && p.semanaFotos == null) p.cargarFotos();
    }
  }

  void _abrir(Partida p) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PantallaLiga(widget.misLigas, p)));
  }

  Future<void> _nueva(ModoLiga modo) async {
    final m = widget.misLigas;
    switch (modo) {
      case ModoLiga.maquina:
      case ModoLiga.prueba:
        _abrir(m.empezarLocal(directo: modo == ModoLiga.maquina));
      case ModoLiga.amigos:
        final p = await Navigator.of(context)
            .push<Partida>(MaterialPageRoute(builder: (_) => PantallaOnline(m)));
        if (p != null && mounted) _abrir(p);
      case ModoLiga.publica:
        final p = await Navigator.of(context)
            .push<Partida>(MaterialPageRoute(builder: (_) => PantallaPublica(m)));
        if (p != null && mounted) _abrir(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.misLigas;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: m,
          builder: (context, _) {
            final hayProxima = proximaJornada() <= datosLiga.jornadas.length;
            return ListView(padding: const EdgeInsets.all(20), children: [
              Row(children: [
                Expanded(child: Text('Liga Fantasy', style: titulo.copyWith(fontSize: 36, color: colorOro))),
                IconButton(
                  tooltip: 'Normas',
                  icon: const Icon(Icons.menu_book),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => Scaffold(appBar: AppBar(title: const Text('Normas')), body: const PantallaNormas()))),
                ),
              ]),
              Text('LaLiga ${datosLiga.temporada} · ${datosLiga.jugadores.length} jugadores',
                  style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              if (m.servidor != null && (m.conCuenta || m.hayOnline)) ...[
                CajaCuenta(m),
                const SizedBox(height: 8),
              ],
              if (m.ligas.isNotEmpty) ...[
                Text('Mis ligas', style: titulo.copyWith(fontSize: 22)),
                const SizedBox(height: 8),
                for (final p in m.ligas) _TarjetaLiga(p, onTap: () => _abrir(p)),
                const SizedBox(height: 12),
              ],
              Text(m.ligas.isEmpty ? '¿Cómo quieres jugar?' : 'Nueva liga', style: titulo.copyWith(fontSize: 22)),
              const SizedBox(height: 8),
              _Modo(Icons.groups, ModoLiga.amigos, hayProxima ? () => _nueva(ModoLiga.amigos) : null),
              _Modo(Icons.public, ModoLiga.publica, hayProxima ? () => _nueva(ModoLiga.publica) : null),
              _Modo(Icons.smart_toy, ModoLiga.maquina, hayProxima ? () => _nueva(ModoLiga.maquina) : null,
                  abierta: m.deModo(ModoLiga.maquina) != null),
              _Modo(Icons.science, ModoLiga.prueba, () => _nueva(ModoLiga.prueba),
                  abierta: m.deModo(ModoLiga.prueba) != null),
              if (!hayProxima)
                const Text('La temporada ya ha terminado: solo queda el modo prueba.',
                    style: TextStyle(color: Colors.white54)),
              const SizedBox(height: 8),
              const Text(
                'Los jugadores, partidos y estadísticas son reales. '
                'La nota de cada jugador la calcula el juego con sus estadísticas.',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// La próxima jornada de LaLiga que todavía no ha empezado.
int proximaJornada() {
  var j = datosLiga.jornadaEnCurso;
  if (j <= datosLiga.jornadas.length && datosLiga.inicioJornada(j).isBefore(DateTime.now())) j++;
  return j;
}

class _Modo extends StatelessWidget {
  const _Modo(this.icono, this.modo, this.onTap, {this.abierta = false});
  final IconData icono;
  final ModoLiga modo;
  final VoidCallback? onTap;
  final bool abierta;

  @override
  Widget build(BuildContext context) => Card(
        color: colorPanel,
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Icon(icono, color: onTap == null ? Colors.white24 : colorOro, size: 34),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(modo.titulo, style: titulo.copyWith(fontSize: 19)),
                  const SizedBox(height: 2),
                  Text(abierta ? 'Ya tienes una: tócala para abrirla.' : modo.descripcion,
                      style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Colors.white38),
            ]),
          ),
        ),
      );
}

class _TarjetaLiga extends StatelessWidget {
  const _TarjetaLiga(this.p, {required this.onTap});
  final Partida p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icono = switch (p.modo) {
      ModoLiga.amigos => Icons.groups,
      ModoLiga.publica => Icons.public,
      ModoLiga.maquina => Icons.smart_toy,
      ModoLiga.prueba => Icons.science,
    };
    final String estado;
    if (p.esOnline && !p.online!.jugando) {
      estado = 'Sala de espera · ${p.online!.miembros.length} apuntados';
    } else if (p.finTemporada) {
      estado = 'Temporada terminada';
    } else {
      final puesto = p.tabla.indexWhere((f) => f.participante == p.yo) + 1;
      estado = 'Jornada ${p.jornada} · ${p.textoRival} · $puestoº de ${p.participantes.length}';
    }
    final foto = p.fotoDeLaSemana;
    return Card(
      color: colorPanel,
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (foto != null) FotoGanadora(p, foto, alto: 150),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Icon(icono, color: colorOro),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.nombre, style: titulo.copyWith(fontSize: 19)),
                  Text('${p.modo.titulo} · $estado', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  if (p.directo && !p.cerrada && p.cierre != null && !(p.esOnline && !p.online!.jugando))
                    Text(p.guardada == null ? 'Te falta guardar tu 11 · cierra ${fechaCorta(p.cierre!)}' : 'Tu 11 está guardado',
                        style: TextStyle(color: p.guardada == null ? colorOro : Colors.white54, fontSize: 12)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Colors.white38),
            ]),
          ),
        ]),
      ),
    );
  }
}
