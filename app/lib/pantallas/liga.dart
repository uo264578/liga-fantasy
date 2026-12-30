import 'package:material_ui/material_ui.dart';

import '../estado/mis_ligas.dart';
import '../estado/partida.dart';
import '../main.dart';
import 'album.dart';
import 'alineacion.dart';
import 'clasificacion.dart';
import 'fotos.dart';
import 'jornada.dart';
import 'normas.dart';
import 'online.dart';

/// Una liga abierta: sus pestañas (o la sala de espera si aún no ha empezado).
class PantallaLiga extends StatefulWidget {
  const PantallaLiga(this.misLigas, this.partida, {super.key});
  final MisLigas misLigas;
  final Partida partida;

  @override
  State<PantallaLiga> createState() => _PantallaLigaState();
}

class _PantallaLigaState extends State<PantallaLiga> {
  int pestana = 0;

  @override
  void initState() {
    super.initState();
    final p = widget.partida..activar();
    if (p.esOnline) {
      p.sincronizar().catchError((_) {});
      p.cargarFotos();
    }
  }

  @override
  void dispose() {
    if (identical(Partida.activa, widget.partida)) Partida.activa = null;
    super.dispose();
  }

  Future<void> _salir() async {
    final p = widget.partida;
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(p.esOnline ? '¿Salir de esta liga?' : '¿Borrar esta liga?'),
        content: Text(p.esOnline
            ? 'Dejarás de verla en este móvil (los demás seguirán jugándola). Con tu cuenta puedes recuperarla.'
            : 'Se borran los resultados, el álbum y tu alineación de esta liga.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(p.esOnline ? 'Salir' : 'Borrar')),
        ],
      ),
    );
    if (si != true || !mounted) return;
    Navigator.of(context).pop();
    await widget.misLigas.quitar(p);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.partida;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final appBar = AppBar(
          title: Text(p.nombre, overflow: TextOverflow.ellipsis),
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'normas') {
                  Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => Scaffold(appBar: AppBar(title: const Text('Normas')), body: const PantallaNormas())));
                } else {
                  _salir();
                }
              },
              itemBuilder: (_) => [
                if (p.esOnline) const PopupMenuItem(value: 'normas', child: Text('Normas')),
                PopupMenuItem(value: 'salir', child: Text(p.esOnline ? 'Salir de esta liga' : 'Borrar esta liga')),
              ],
            ),
          ],
        );
        if (p.esOnline && !p.online!.jugando) {
          return Scaffold(appBar: appBar, body: SalaEspera(p, alSalir: _salir));
        }
        final pantallas = [
          PantallaAlineacion(p, irAJornada: () => setState(() => pestana = 1)),
          PantallaJornada(p, irAAlineacion: () => setState(() => pestana = 0)),
          PantallaAlbum(p),
          PantallaClasificacion(p),
          if (p.esOnline) PantallaFotos(p) else const PantallaNormas(),
        ];
        return Scaffold(
          appBar: appBar,
          body: SafeArea(top: false, child: pantallas[pestana]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: pestana,
            onDestinationSelected: (i) => setState(() => pestana = i),
            backgroundColor: colorPanel,
            destinations: [
              const NavigationDestination(icon: Icon(Icons.sports_soccer), label: 'Alineación'),
              const NavigationDestination(icon: Icon(Icons.flash_on), label: 'Jornada'),
              const NavigationDestination(icon: Icon(Icons.collections_bookmark), label: 'Álbum'),
              const NavigationDestination(icon: Icon(Icons.emoji_events), label: 'Clasificación'),
              if (p.esOnline)
                const NavigationDestination(icon: Icon(Icons.photo_library), label: 'Fotos')
              else
                const NavigationDestination(icon: Icon(Icons.menu_book), label: 'Normas'),
            ],
          ),
        );
      },
    );
  }
}
