import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../estado/mis_ligas.dart';
import '../estado/partida.dart';
import '../main.dart';
import 'comun.dart';
import 'cuenta.dart';

/// Crear una liga con amigos o unirse a una con el código. Al terminar
/// devuelve la liga (Navigator.pop).
class PantallaOnline extends StatefulWidget {
  const PantallaOnline(this.misLigas, {super.key});
  final MisLigas misLigas;

  @override
  State<PantallaOnline> createState() => _PantallaOnlineState();
}

class _PantallaOnlineState extends State<PantallaOnline> {
  final nombre = TextEditingController();
  final liga = TextEditingController(text: 'Liga de amigos');
  final codigo = TextEditingController();
  String? error;

  @override
  void dispose() {
    nombre.dispose();
    liga.dispose();
    codigo.dispose();
    super.dispose();
  }

  Future<void> _hacer(Future<Partida> Function() f) async {
    if (nombre.text.trim().isEmpty) {
      setState(() => error = 'Escribe tu nombre');
      return;
    }
    setState(() => error = null);
    try {
      final p = await f();
      if (mounted) Navigator.of(context).pop(p);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.misLigas;
    return Scaffold(
      appBar: AppBar(title: const Text('Liga con amigos')),
      body: ListenableBuilder(
        listenable: p,
        builder: (context, _) {
          final ocupado = p.ocupado;
          if (p.servidor == null) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Esta versión de la app todavía no tiene configurado el servidor de la liga online. '
                  'Hay que crear un proyecto gratis de Firebase y poner sus datos en '
                  'app/lib/online/config.dart (los pasos están en docs/online.md).'),
            );
          }
          return ListView(padding: const EdgeInsets.all(20), children: [
            const Text('Juega contra tus amigos de verdad: cada uno hace su 11 en su móvil y los puntos salen '
                'de los partidos reales de LaLiga.',
                style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            CajaCuenta(p),
            if (p.conCuenta) ...[
            const SizedBox(height: 16),
            TextField(
              controller: nombre,
              maxLength: 16,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Tu nombre en la liga', border: OutlineInputBorder()),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(error!, style: const TextStyle(color: colorRojo)),
              ),
            if (ocupado) const LinearProgressIndicator(),
            const SizedBox(height: 8),
            _Caja('Crear una liga', Icons.add_circle_outline, [
              TextField(
                controller: liga,
                maxLength: 24,
                decoration: const InputDecoration(labelText: 'Nombre de la liga', border: OutlineInputBorder()),
              ),
              FilledButton(
                onPressed: ocupado
                    ? null
                    : () => _hacer(() => p.crearAmigos(nombreLiga: liga.text, miNombre: nombre.text)),
                child: const Text('Crear liga'),
              ),
              const Text('Te dará un código para pasárselo a tus amigos.',
                  style: TextStyle(color: Colors.white54, fontSize: 13)),
            ]),
            _Caja('Unirme a una liga', Icons.group_add, [
              TextField(
                controller: codigo,
                maxLength: 6,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Código de la liga', border: OutlineInputBorder()),
              ),
              FilledButton(
                onPressed: ocupado ? null : () => _hacer(() => p.unirseAmigos(codigo.text, nombre.text)),
                child: const Text('Unirme'),
              ),
            ]),
            ],
          ]);
        },
      ),
    );
  }
}

class _Caja extends StatelessWidget {
  const _Caja(this.titulo_, this.icono, this.hijos);
  final String titulo_;
  final IconData icono;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: colorPanel, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icono, color: colorOro),
            const SizedBox(width: 8),
            Text(titulo_, style: titulo.copyWith(fontSize: 20, color: colorOro)),
          ]),
          const SizedBox(height: 12),
          for (final h in hijos) Padding(padding: const EdgeInsets.only(bottom: 6), child: h),
        ]),
      );
}

/// Buscar una liga pública (hasta 20) que empiece en la próxima jornada.
class PantallaPublica extends StatefulWidget {
  const PantallaPublica(this.misLigas, {super.key});
  final MisLigas misLigas;

  @override
  State<PantallaPublica> createState() => _PantallaPublicaState();
}

class _PantallaPublicaState extends State<PantallaPublica> {
  final nombre = TextEditingController();
  String? error;

  @override
  void dispose() {
    nombre.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    if (nombre.text.trim().isEmpty) {
      setState(() => error = 'Escribe tu nombre');
      return;
    }
    setState(() => error = null);
    try {
      final p = await widget.misLigas.unirsePublica(nombre.text);
      if (mounted) Navigator.of(context).pop(p);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.misLigas;
    return Scaffold(
      appBar: AppBar(title: const Text('Liga pública')),
      body: ListenableBuilder(
        listenable: m,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(20), children: [
          Text(
              'Juega contra gente que no conoces. Te metemos en una liga de hasta '
              '${LigaOnline.maxPublica} que empieza en la próxima jornada de LaLiga. Hasta que empieza puede '
              'entrar más gente, así que tu rival se sabrá cuando empiece la jornada.',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 16),
          if (m.servidor == null)
            const Text('Esta versión de la app no tiene configurado el servidor.')
          else ...[
            CajaCuenta(m),
            if (m.conCuenta) ...[
              const SizedBox(height: 16),
              TextField(
                controller: nombre,
                maxLength: 16,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Tu nombre en la liga', border: OutlineInputBorder(),
                    helperText: 'Lo verán los demás: no pongas tu nombre completo.'),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(error!, style: const TextStyle(color: colorRojo)),
                ),
              if (m.ocupado) const LinearProgressIndicator(),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: m.ocupado ? null : _buscar,
                icon: const Icon(Icons.search),
                label: const Text('Buscar liga'),
              ),
            ],
          ],
        ]),
      ),
    );
  }
}

/// Esperando a que se apunten todos y a que quien creó la liga la empiece.
class SalaEspera extends StatelessWidget {
  const SalaEspera(this.partida, {super.key, this.alSalir});
  final Partida partida;
  final VoidCallback? alSalir;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final l = p.online!;
    final proxima = p.proximaJornadaReal;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => p.sincronizar().catchError((_) {}),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Text(l.nombre, style: titulo.copyWith(fontSize: 32, color: colorOro)),
            const SizedBox(height: 4),
            const Text('Pasa este código a tus amigos para que se unan:', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colorPanel,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colorOro),
                  ),
                  child: SelectableText(l.codigo,
                      style: titulo.copyWith(fontSize: 40, letterSpacing: 8, color: Colors.white)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Copiar código',
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: l.codigo));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Código copiado')));
                },
              ),
            ]),
            const SizedBox(height: 20),
            Text('Apuntados (${l.miembros.length})', style: titulo.copyWith(fontSize: 20)),
            for (final e in l.miembros.entries)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: e.key == p.miUid ? colorOro : Colors.white24,
                  child: Text(e.value.characters.first,
                      style: titulo.copyWith(color: e.key == p.miUid ? colorFondo : Colors.white)),
                ),
                title: Text(e.value + (e.key == p.miUid ? ' (tú)' : ''), style: titulo.copyWith(fontSize: 17)),
                subtitle: e.key == l.creador ? const Text('Creó la liga') : null,
              ),
            const SizedBox(height: 12),
            if (p.errorServidor != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(p.errorServidor!, style: const TextStyle(color: colorRojo)),
              ),
            if (p.sincronizando) const LinearProgressIndicator(),
            if (p.soyCreador) ...[
              Text(
                proxima <= p.jornadasLaLiga
                    ? 'Cuando estéis todos, empieza la liga. La primera jornada será la $proxima de LaLiga '
                        '(${fechaCorta(p.online!.cierres[proxima] ?? _inicio(p, proxima))}). '
                        'Después ya no se podrá unir nadie más.'
                    : 'La temporada ya ha terminado.',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: p.sincronizando || l.miembros.length < 2 || proxima > p.jornadasLaLiga
                    ? null
                    : () => p.empezarLigaOnline().catchError((_) {}),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Empezar la liga'),
              ),
            ] else
              const Text('Esperando a que quien creó la liga la empiece. Desliza hacia abajo o pulsa '
                  'Actualizar para ver si ya ha empezado.',
                  style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: p.sincronizando ? null : () => p.sincronizar().catchError((_) {}),
              icon: const Icon(Icons.sync),
              label: const Text('Actualizar'),
            ),
            const SizedBox(height: 24),
            TextButton(
              onPressed: alSalir,
              child: const Text('Salir de esta liga', style: TextStyle(color: Colors.white54)),
            ),
          ]),
        ),
      ),
    );
  }

  static DateTime _inicio(Partida p, int j) => p.cierreDeJornada(j);
}
