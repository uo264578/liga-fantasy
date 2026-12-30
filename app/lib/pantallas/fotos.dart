import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../estado/partida.dart';
import '../main.dart';
import 'comun.dart';

/// Como mucho lo que ocupa una foto al subirla (el servidor admite 750 KB).
const _maxBytes = 600 * 1024;

/// Reduce la foto para subirla: 1080 px de lado como mucho, en JPEG.
Uint8List? comprimirFoto(Uint8List bytes) {
  if (bytes.length <= _maxBytes && _esJpeg(bytes)) return bytes;
  final imagen = img.decodeImage(bytes);
  if (imagen == null) return null;
  var lado = 1080;
  var calidad = 80;
  while (true) {
    final grande = imagen.width > imagen.height ? imagen.width : imagen.height;
    final reducida = grande > lado
        ? img.copyResize(imagen,
            width: imagen.width >= imagen.height ? lado : null, height: imagen.height > imagen.width ? lado : null)
        : imagen;
    final jpg = img.encodeJpg(reducida, quality: calidad);
    if (jpg.length <= _maxBytes || lado <= 320) return jpg;
    lado = (lado * 0.75).round();
    calidad = calidad > 60 ? calidad - 10 : calidad;
  }
}

bool _esJpeg(Uint8List b) => b.length > 2 && b[0] == 0xFF && b[1] == 0xD8;

/// La foto ganadora de la semana pasada.
class FotoGanadora extends StatelessWidget {
  const FotoGanadora(this.partida, this.foto, {super.key, this.alto = 220});
  final Partida partida;
  final FotoLiga foto;
  final double alto;

  @override
  Widget build(BuildContext context) => Stack(children: [
        SizedBox(
          height: alto,
          width: double.infinity,
          child: Image.memory(foto.imagen, fit: BoxFit.cover, gaplessPlayback: true),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 8),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
              ),
            ),
            child: Row(children: [
              const Icon(Icons.emoji_events, color: colorOro, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Foto de la semana · ${partida.autorDe(foto)} · ${partida.semanaAnterior?.votosDe(foto.id) ?? 0} votos',
                  style: titulo.copyWith(fontSize: 15, color: Colors.white),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ]),
          ),
        ),
      ]);
}

/// La ganadora de la semana pasada, arriba en la pestaña Jornada.
class BannerFotoSemana extends StatelessWidget {
  const BannerFotoSemana(this.partida, {super.key});
  final Partida partida;

  @override
  Widget build(BuildContext context) {
    final f = partida.fotoDeLaSemana;
    if (f == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GestureDetector(
          onTap: () => _verFoto(context, partida, f, votable: false),
          child: FotoGanadora(partida, f),
        ),
      ),
    );
  }
}

/// Pestaña Fotos: subir memes de la semana, votar y ver la ganadora.
class PantallaFotos extends StatefulWidget {
  const PantallaFotos(this.partida, {super.key});
  final Partida partida;

  @override
  State<PantallaFotos> createState() => _PantallaFotosState();
}

class _PantallaFotosState extends State<PantallaFotos> {
  bool subiendo = false;

  @override
  void initState() {
    super.initState();
    widget.partida.cargarFotos();
  }

  Future<void> _subir() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final elegida = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1080, maxHeight: 1080, imageQuality: 80);
      if (elegida == null) return;
      setState(() => subiendo = true);
      final bytes = await elegida.readAsBytes();
      final lista = comprimirFoto(bytes);
      if (lista == null) throw ErrorServidor('No se ha podido leer esa imagen');
      await widget.partida.subirFoto(lista);
      messenger.showSnackBar(const SnackBar(content: Text('Foto subida')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => subiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.partida;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final fotos = p.fotosVisibles;
        final fin = p.finVotacion;
        final abierta = fin != null && p.reloj().isBefore(fin);
        final quedan = SemanaFotos.maxPorPersona - p.misFotos;
        return RefreshIndicator(
          onRefresh: p.cargarFotos,
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            BannerFotoSemana(p),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text('Foto de la semana · jornada ${p.semanaActual}',
                  style: titulo.copyWith(fontSize: 22, color: colorOro)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                abierta
                    ? 'Sube tus memes de la semana (hasta ${SemanaFotos.maxPorPersona}) y vota tu favorito. '
                        'La votación acaba el ${fechaCorta(fin)}, cuando empieza la siguiente jornada: '
                        'la ganadora sale en el inicio.'
                    : 'La votación de esta semana ha terminado.',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FilledButton.icon(
                onPressed: !abierta || quedan <= 0 || subiendo ? null : _subir,
                icon: subiendo
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_photo_alternate),
                label: Text(quedan <= 0 ? 'Ya has subido ${SemanaFotos.maxPorPersona}' : 'Subir foto (te quedan $quedan)'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                'Sube solo cosas que todos puedan ver. Si una foto no debería estar, denúnciala: '
                'con varias denuncias se oculta.',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ),
            if (p.cargandoFotos) const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
            if (p.errorServidor != null && !p.cargandoFotos)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(p.errorServidor!, style: const TextStyle(color: colorRojo)),
              ),
            if (fotos.isEmpty && !p.cargandoFotos)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Todavía no hay fotos esta semana. ¡Sube la primera!',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final f in fotos) _Miniatura(p, f, onTap: () => _verFoto(context, p, f, votable: abierta)),
                ],
              ),
            ),
          ]),
        );
      },
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura(this.p, this.f, {required this.onTap});
  final Partida p;
  final FotoLiga f;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final votada = p.miVoto == f.id;
    final mia = f.uid == p.miUid;
    final votos = p.semanaFotos?.votosDe(f.id) ?? 0;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(fit: StackFit.expand, children: [
          Image.memory(f.imagen, fit: BoxFit.cover, gaplessPlayback: true),
          if (votada)
            Container(
              decoration: BoxDecoration(
                  border: Border.all(color: colorOro, width: 4), borderRadius: BorderRadius.circular(12)),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: Colors.black54,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(children: [
                Expanded(
                  child: Text(mia ? 'Tuya' : p.autorDe(f),
                      overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                ),
                Icon(votada ? Icons.favorite : Icons.favorite_border, size: 16, color: colorOro),
                const SizedBox(width: 3),
                Text('$votos', style: titulo.copyWith(fontSize: 14)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

Future<void> _verFoto(BuildContext context, Partida p, FotoLiga f, {required bool votable}) {
  final mia = f.uid == p.miUid;
  final messenger = ScaffoldMessenger.of(context);
  Future<void> hacer(BuildContext c, Future<void> Function() accion, String ok) async {
    Navigator.of(c).pop();
    try {
      await accion();
      messenger.showSnackBar(SnackBar(content: Text(ok)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  return showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      backgroundColor: colorPanel,
      insetPadding: const EdgeInsets.all(12),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: InteractiveViewer(child: Image.memory(f.imagen, fit: BoxFit.contain)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Text('${mia ? 'Tu foto' : 'De ${p.autorDe(f)}'} · ${fechaCorta(f.fecha)}',
              style: const TextStyle(color: Colors.white70)),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
            if (!mia && votable)
              FilledButton.icon(
                onPressed: p.miVoto == f.id ? null : () => hacer(c, () => p.votarFoto(f.id), 'Voto guardado'),
                icon: const Icon(Icons.favorite),
                label: Text(p.miVoto == f.id ? 'Tu voto' : 'Votar'),
              ),
            if (mia)
              TextButton.icon(
                onPressed: () => hacer(c, () => p.borrarFoto(f.id), 'Foto borrada'),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Borrar'),
              )
            else
              TextButton.icon(
                onPressed: () => hacer(c, () => p.denunciarFoto(f.id), 'Foto denunciada: ya no la verás'),
                icon: const Icon(Icons.flag_outlined, color: colorRojo),
                label: const Text('Denunciar', style: TextStyle(color: colorRojo)),
              ),
            TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Cerrar')),
          ]),
        ),
      ]),
    ),
  );
}
