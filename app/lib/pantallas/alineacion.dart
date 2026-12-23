import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../datos/equipos.dart';
import '../datos/jugadores.dart';
import '../estado/partida.dart';
import '../main.dart';
import '../widgets/carta.dart';
import 'comun.dart';

class PantallaAlineacion extends StatelessWidget {
  const PantallaAlineacion(this.partida, {super.key, required this.irAJornada});
  final Partida partida;
  final VoidCallback irAJornada;

  @override
  Widget build(BuildContext context) {
    final p = partida;
    final errores = p.errores;
    return Column(children: [
      Cabecera(p),
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final f in formacionesValidas)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(f.nombre, style: titulo.copyWith(fontSize: 16)),
                  selected: p.formacion.nombre == f.nombre,
                  onSelected: p.cerrada ? null : (_) => p.cambiarFormacion(f),
                ),
              ),
          ],
        ),
      ),
      Expanded(child: _Campo(p)),
      if (p.cerrada)
        _Aviso('La jornada ya ha empezado: este es tu 11. Mira los puntos en "Jornada".', Icons.lock, colorOro)
      else if (p.finTemporada)
        _Aviso('La temporada ha terminado.', Icons.flag, colorOro)
      else if (errores.isNotEmpty && p.miAlineacion.length == 11)
        _Aviso(errores.join('\n'), Icons.error_outline, colorRojo)
      else if (p.esOnline && p.pendienteSubir && !p.sincronizando)
        _Aviso('No se pudo subir tu 11 al servidor: ${p.errorServidor ?? 'sin conexión'}', Icons.cloud_off, colorRojo,
            accion: ('Reintentar', () => p.reintentarSubida().catchError((_) {})))
      else if (p.esOnline && p.pendienteSubir)
        _Aviso('Subiendo tu 11…', Icons.cloud_upload, colorOro)
      else if (p.guardada != null && p.hayCambios)
        _Aviso('Tienes cambios sin guardar. Si empieza la jornada se jugará el 11 guardado.', Icons.edit_note,
            colorOro, accion: ('Deshacer', p.descartarCambios))
      else if (p.guardada != null)
        _Aviso('11 guardado. Puedes cambiarlo hasta que empiece la jornada.', Icons.check_circle, colorVerde),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Row(children: [
          IconButton.filledTonal(
            tooltip: 'Vaciar',
            onPressed: p.cerrada || p.miAlineacion.isEmpty ? null : p.vaciar,
            icon: const Icon(Icons.delete_outline),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: p.cerrada || p.miAlineacion.length == 11 ? null : p.autocompletar,
              icon: const Icon(Icons.auto_awesome),
              label: Text('Rellenar', style: titulo.copyWith(fontSize: 18)),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              onPressed: p.cerrada
                  ? irAJornada
                  : p.puedeGuardar
                      ? p.guardarAlineacion
                      : null,
              child: Text(p.cerrada
                  ? 'Ver jornada'
                  : p.guardada != null && !p.hayCambios
                      ? 'Guardado'
                      : 'Guardar 11'),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto, this.icono, this.color, {this.accion});
  final String texto;
  final IconData icono;
  final Color color;
  final (String, VoidCallback)? accion;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Row(children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(texto)),
          if (accion != null)
            TextButton(onPressed: accion!.$2, child: Text(accion!.$1, style: const TextStyle(color: colorOro))),
        ]),
      );
}

/// El campo con las cuatro líneas (delanteros arriba, portero abajo).
class _Campo extends StatelessWidget {
  const _Campo(this.partida);
  final Partida partida;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2F8F46), Color(0xFF237536)],
        ),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final ancho = (c.maxWidth / 5.6).clamp(48.0, 96.0);
        final alto = c.maxHeight / 4;
        final anchoCarta = (alto / 1.38 * 0.86).clamp(40.0, ancho);
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _Lineas())),
          Column(children: [
            for (final pos in Posicion.values.reversed)
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < partida.cuantosPor(pos); i++)
                      _Hueco(partida, pos, i, anchoCarta.toDouble()),
                  ],
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}

class _Lineas extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final campo = Rect.fromLTWH(8, 8, s.width - 16, s.height - 16);
    canvas.clipRect(campo);
    canvas.drawRRect(RRect.fromRectAndRadius(campo, const Radius.circular(12)), p);
    // Arriba está la línea de medio campo, con medio círculo central.
    canvas.drawCircle(Offset(s.width / 2, campo.top), s.width * 0.14, p);
    final area = Rect.fromLTWH(s.width * 0.2, campo.bottom - s.height * 0.17, s.width * 0.6, s.height * 0.17);
    canvas.drawRect(area, p);
    final areaPeq = Rect.fromLTWH(s.width * 0.36, campo.bottom - s.height * 0.065, s.width * 0.28, s.height * 0.065);
    canvas.drawRect(areaPeq, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _Hueco extends StatelessWidget {
  const _Hueco(this.partida, this.posicion, this.indice, this.ancho);
  final Partida partida;
  final Posicion posicion;
  final int indice;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    final j = partida.huecos[posicion]![indice];
    return GestureDetector(
      onTap: () => j == null ? elegirJugador(context, partida, posicion, indice) : _opciones(context, j),
      child: j != null
          ? MiniCarta(j, ancho: ancho, puntos: partida.puntosJugador(j))
          : Container(
              width: ancho,
              height: ancho * 1.38,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(ancho * 0.12),
                border: Border.all(color: Colors.white54, width: 1.5),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add, color: Colors.white70, size: ancho * 0.4),
                Text(posicion.abreviatura, style: titulo.copyWith(color: Colors.white70, fontSize: ancho * 0.2)),
              ]),
            ),
    );
  }

  void _opciones(BuildContext context, Jugador j) {
    if (partida.cerrada) {
      final d = partida.desgloseJugador(j);
      verCarta(context, j,
          desglose: d, jugo: d != null, pendiente: partida.puntosJugador(j) == null, enJuego: partida.enJuego(j));
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: colorPanel,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CartaJugador(j, ancho: 140),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(j.nombre, style: titulo.copyWith(fontSize: 22)),
                Text('${j.posicion.nombre} · ${j.equipo}'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    elegirJugador(context, partida, posicion, indice);
                  },
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Cambiar'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    partida.ponerJugador(posicion, indice, null);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.close),
                  label: const Text('Quitar'),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Lista para elegir un jugador de esa posición.
Future<void> elegirJugador(BuildContext context, Partida partida, Posicion posicion, int indice) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: colorPanel,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => _Selector(partida, posicion, indice, scroll),
    ),
  );
}

class _Selector extends StatefulWidget {
  const _Selector(this.partida, this.posicion, this.indice, this.scroll);
  final Partida partida;
  final Posicion posicion;
  final int indice;
  final ScrollController scroll;

  @override
  State<_Selector> createState() => _SelectorState();
}

class _SelectorState extends State<_Selector> {
  String busqueda = '';
  int? equipoId;
  bool soloAsequibles = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.partida;
    final actual = p.huecos[widget.posicion]![widget.indice];
    final enAlineacion = p.miAlineacion.map((j) => j.id).toSet();
    final disponible = p.miPresupuesto - p.gastado + (actual?.precio ?? 0);
    final texto = busqueda.toLowerCase();
    final lista = catalogo
        .where((j) =>
            j.posicion == widget.posicion &&
            (equipoId == null || j.equipoId == equipoId) &&
            (texto.isEmpty || j.nombre.toLowerCase().contains(texto) || j.equipo.toLowerCase().contains(texto)) &&
            (!soloAsequibles || j.precio <= disponible))
        .toList()
      ..sort((a, b) => b.precio.compareTo(a.precio));

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(children: [
          Text('Elige ${widget.posicion.nombre.toLowerCase()}', style: titulo.copyWith(fontSize: 22)),
          const Spacer(),
          Text('Puedes gastar $disponible M', style: titulo.copyWith(color: colorOro)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Buscar jugador o equipo',
            isDense: true,
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => busqueda = v),
        ),
      ),
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FilterChip(
                label: const Text('Me lo puedo permitir'),
                selected: soloAsequibles,
                onSelected: (v) => setState(() => soloAsequibles = v),
              ),
            ),
            for (final e in equipos)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  avatar: Escudo(e, tamano: 16, conSiglas: false, borde: Colors.white70),
                  label: Text(e.siglas),
                  selected: equipoId == e.id,
                  onSelected: (v) => setState(() => equipoId = v ? e.id : null),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: ListView.builder(
          controller: widget.scroll,
          itemCount: lista.length,
          itemBuilder: (context, i) {
            final j = lista[i];
            final yaEsta = enAlineacion.contains(j.id) && j.id != actual?.id;
            final caro = j.precio > disponible;
            return FilaJugador(
              j,
              apagado: yaEsta || caro,
              derecha: Text(yaEsta ? 'Ya está' : '${j.precio} M',
                  style: titulo.copyWith(fontSize: 18, color: caro ? colorRojo : colorOro)),
              onTap: yaEsta || caro
                  ? null
                  : () {
                      p.ponerJugador(widget.posicion, widget.indice, j);
                      Navigator.pop(context);
                    },
            );
          },
        ),
      ),
    ]);
  }
}
