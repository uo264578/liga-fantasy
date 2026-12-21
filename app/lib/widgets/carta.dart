import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../datos/equipos.dart';
import '../datos/jugadores.dart';

enum Rareza {
  bronce('Bronce', [Color(0xFFF3D2B3), Color(0xFFCD8F5A), Color(0xFF8C5530)], Color(0xFF3A2010)),
  plata('Plata', [Color(0xFFF7F9FB), Color(0xFFC3CBD3), Color(0xFF7D8894)], Color(0xFF232A31)),
  oro('Oro', [Color(0xFFFFF3C4), Color(0xFFF2C94C), Color(0xFF8A6418)], Color(0xFF2A1D05)),
  especial('Especial', [Color(0xFFE9D8FF), Color(0xFF9B6BFF), Color(0xFF3A1D7A)], Color(0xFF1C0D3D));

  const Rareza(this.nombre, this.degradado, this.tinta);
  final String nombre;
  final List<Color> degradado;
  final Color tinta;

  static Rareza de(Jugador j) => j.precio >= 80
      ? especial
      : j.precio >= 35
          ? oro
          : j.precio >= 15
              ? plata
              : bronce;
}

const _lilita = TextStyle(fontFamily: 'Lilita');

/// Carta grande del jugador (mismo diseño que docs/carta). Se dibuja a
/// 320x460 y se escala al ancho que se pida.
class CartaJugador extends StatelessWidget {
  const CartaJugador(this.jugador, {super.key, this.ancho = 280, this.puntos});

  final Jugador jugador;
  final double ancho;
  final int? puntos;

  @override
  Widget build(BuildContext context) {
    final r = Rareza.de(jugador);
    final equipo = equipoPorId[jugador.equipoId]!;
    final tinta = r.tinta;
    return SizedBox(
      width: ancho,
      height: ancho * 460 / 320,
      child: FittedBox(
        child: SizedBox(
          width: 320,
          height: 460,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: r.degradado,
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 4),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 12))],
            ),
            child: Stack(children: [
              Positioned(
                left: 22,
                top: 18,
                child: Column(children: [
                  Text(jugador.dorsal?.toString() ?? '', style: _lilita.copyWith(fontSize: 46, color: tinta, height: 1)),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: tinta, borderRadius: BorderRadius.circular(8)),
                    child: Text(jugador.posicion.abreviatura,
                        style: _lilita.copyWith(fontSize: 22, color: r.degradado.first)),
                  ),
                  const SizedBox(height: 6),
                  Text('${puntosTemporada[jugador.id] ?? 0}',
                      style: _lilita.copyWith(fontSize: 28, color: tinta, height: 1)),
                  Text('pts', style: _lilita.copyWith(fontSize: 14, color: tinta.withValues(alpha: 0.75), height: 1)),
                ]),
              ),
              Positioned(
                right: 16,
                top: 22,
                width: 62,
                child: Column(children: [
                  Escudo(equipo, tamano: 54, borde: tinta, conSiglas: false),
                  const SizedBox(height: 4),
                  Text(equipo.siglas, style: _lilita.copyWith(fontSize: 22, color: tinta, height: 1)),
                ]),
              ),
              Positioned(
                left: 50,
                top: 66,
                child: SizedBox(width: 220, height: 230, child: CustomPaint(painter: _Avatar(jugador, equipo, r))),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 106,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(jugador.nombre.toUpperCase(),
                      style: _lilita.copyWith(fontSize: 38, color: tinta, letterSpacing: 1)),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 86,
                child: Text(equipo.nombre,
                    textAlign: TextAlign.center,
                    style: _lilita.copyWith(fontSize: 17, color: tinta.withValues(alpha: 0.75))),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 18,
                height: 58,
                child: Container(
                  decoration: BoxDecoration(color: tinta, borderRadius: BorderRadius.circular(14)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    _dato('${jugador.precio} M', 'Precio', r),
                    if (puntos != null) _dato('$puntos', 'Jornada', r),
                    _dato(r.nombre, 'Rareza', r),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _dato(String valor, String etiqueta, Rareza r) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(valor, style: _lilita.copyWith(fontSize: 24, color: Colors.white, height: 1.05)),
          Text(etiqueta, style: _lilita.copyWith(fontSize: 13, color: r.degradado.first.withValues(alpha: 0.85))),
        ],
      );
}

/// Carta pequeña para el campo y las listas.
class MiniCarta extends StatelessWidget {
  const MiniCarta(this.jugador, {super.key, this.ancho = 64, this.puntos});

  final Jugador jugador;
  final double ancho;
  final int? puntos;

  @override
  Widget build(BuildContext context) {
    final r = Rareza.de(jugador);
    final equipo = equipoPorId[jugador.equipoId]!;
    return SizedBox(
      width: ancho,
      height: ancho * 1.38,
      child: FittedBox(
        child: SizedBox(
          width: 100,
          height: 138,
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: r.degradado),
                border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 3))],
              ),
            ),
            Positioned(
              left: 6,
              top: 5,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(jugador.posicion.abreviatura, style: _lilita.copyWith(fontSize: 15, color: r.tinta, height: 1.1)),
                Text('${puntosTemporada[jugador.id] ?? 0}',
                    style: _lilita.copyWith(fontSize: 14, color: r.tinta, height: 1.1)),
              ]),
            ),
            Positioned(
              right: 4,
              top: 5,
              width: 26,
              child: Column(children: [
                Escudo(equipo, tamano: 20, borde: r.tinta, conSiglas: false),
                Text(equipo.siglas, style: _lilita.copyWith(fontSize: 10, color: r.tinta, height: 1.2)),
              ]),
            ),
            Positioned(
              left: 12,
              top: 20,
              child: SizedBox(width: 76, height: 80, child: CustomPaint(painter: _Avatar(jugador, equipo, r))),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 36,
              child: Container(
                decoration: BoxDecoration(
                  color: r.tinta,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_apellido(jugador.nombre),
                        style: _lilita.copyWith(fontSize: 15, color: Colors.white, height: 1)),
                  ),
                  Text('${jugador.precio} M',
                      style: _lilita.copyWith(fontSize: 12, color: r.degradado.first, height: 1.1)),
                ]),
              ),
            ),
            if (puntos != null)
              Positioned(
                right: -8,
                top: -8,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: puntos! >= 0 ? const Color(0xFF2EAD5B) : const Color(0xFFD64545),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Text('$puntos', style: _lilita.copyWith(fontSize: 16, color: Colors.white)),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  static String _apellido(String nombre) {
    final partes = nombre.split(' ');
    return partes.length > 2 ? partes.sublist(partes.length - 2).join(' ') : nombre;
  }
}

/// Escudo inventado: forma de escudo con los colores del club y sus siglas.
class Escudo extends StatelessWidget {
  const Escudo(this.equipo, {super.key, this.tamano = 40, this.borde = Colors.black, this.conSiglas = true});

  final Equipo equipo;
  final double tamano;
  final Color borde;
  final bool conSiglas;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamano,
        height: tamano * 56 / 48,
        child: CustomPaint(painter: _PintorEscudo(equipo, borde, conSiglas)),
      );
}

class _PintorEscudo extends CustomPainter {
  _PintorEscudo(this.equipo, this.borde, this.conSiglas);
  final Equipo equipo;
  final Color borde;
  final bool conSiglas;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 56);
    final forma = Path()
      ..moveTo(4, 4)
      ..lineTo(44, 4)
      ..lineTo(44, 28)
      ..cubicTo(44, 42, 34, 50, 24, 54)
      ..cubicTo(14, 50, 4, 42, 4, 28)
      ..close();
    canvas.drawPath(forma, Paint()..color = equipo.color);
    canvas.save();
    canvas.clipPath(forma);
    final p2 = Paint()..color = equipo.color2;
    switch (equipo.diseno) {
      case Diseno.rayas:
        for (var x = 10.0; x < 44; x += 12) {
          canvas.drawRect(Rect.fromLTWH(x, 0, 6, 56), p2);
        }
      case Diseno.franja:
        canvas.drawPath(
            Path()
              ..moveTo(0, 10)
              ..lineTo(10, 0)
              ..lineTo(48, 38)
              ..lineTo(38, 48)
              ..close(),
            p2);
      case Diseno.lisa:
        canvas.drawRect(const Rect.fromLTWH(0, 16, 48, 8), p2);
    }
    canvas.restore();
    canvas.drawPath(
        forma,
        Paint()
          ..color = borde
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    if (conSiglas) {
      final texto = TextPainter(
        text: TextSpan(
          text: equipo.siglas,
          style: _lilita.copyWith(
            fontSize: 12,
            color: Colors.white,
            shadows: const [Shadow(color: Colors.black, blurRadius: 2), Shadow(color: Colors.black, blurRadius: 1)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      texto.paint(canvas, Offset(24 - texto.width / 2, 33));
    }
  }

  @override
  bool shouldRepaint(covariant _PintorEscudo old) => old.equipo != equipo;
}

/// Avatar genérico (no reproduce la cara de nadie): silueta con la camiseta
/// del club. No tenemos datos del aspecto de cada jugador, así que la cara
/// no lleva tonos de piel: va en los colores de la carta (estilo silueta),
/// igual para todos. El peinado varía según el id.
class _Avatar extends CustomPainter {
  _Avatar(this.jugador, this.equipo, this.rareza);
  final Jugador jugador;
  final Equipo equipo;
  final Rareza rareza;

  Color get tinta => rareza.tinta;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 220, size.height / 230);
    final semilla = jugador.id * 2654435761 % 1000;
    final piel = Color.lerp(rareza.degradado[1], Colors.white, 0.45)!;
    final pelo = Color.lerp(tinta, rareza.degradado[2], 0.35)!;
    final contorno = Paint()
      ..color = tinta
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    canvas.drawCircle(const Offset(110, 105), 100, Paint()..color = Colors.white.withValues(alpha: 0.22));

    final cuerpo = Path()
      ..moveTo(20, 230)
      ..cubicTo(24, 178, 50, 152, 82, 144)
      ..lineTo(110, 158)
      ..lineTo(138, 144)
      ..cubicTo(170, 152, 196, 178, 200, 230)
      ..close();
    canvas.drawPath(cuerpo, Paint()..color = equipo.color);
    canvas.save();
    canvas.clipPath(cuerpo);
    final p2 = Paint()..color = equipo.color2;
    switch (equipo.diseno) {
      case Diseno.rayas:
        for (var x = 38.0; x < 200; x += 36) {
          canvas.drawRect(Rect.fromLTWH(x, 140, 18, 100), p2);
        }
      case Diseno.franja:
        canvas.drawPath(
            Path()
              ..moveTo(40, 140)
              ..lineTo(70, 140)
              ..lineTo(200, 240)
              ..lineTo(170, 240)
              ..close(),
            p2);
      case Diseno.lisa:
        break;
    }
    canvas.restore();
    canvas.drawPath(
        Path()
          ..moveTo(82, 144)
          ..lineTo(110, 158)
          ..lineTo(138, 144)
          ..lineTo(132, 136)
          ..lineTo(110, 146)
          ..lineTo(88, 136)
          ..close(),
        p2);
    canvas.drawPath(cuerpo, contorno);

    if (jugador.dorsal != null) {
      final numero = TextPainter(
        text: TextSpan(
          text: '${jugador.dorsal}',
          style: _lilita.copyWith(
            fontSize: 44,
            color: equipo.diseno == Diseno.lisa ? equipo.color2 : Colors.white,
            shadows: [Shadow(color: tinta, blurRadius: 0, offset: const Offset(1.5, 1.5))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      numero.paint(canvas, Offset(110 - numero.width / 2, 170));
    }

    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(96, 112, 28, 30), const Radius.circular(8)),
        Paint()..color = Color.lerp(piel, Colors.black, 0.15)!);
    const cara = Rect.fromLTWH(70, 34, 80, 92);
    canvas.drawOval(cara, Paint()..color = piel);
    // Pelo: tres estilos
    final pintaPelo = Paint()..color = pelo;
    switch (semilla % 3) {
      case 0:
        canvas.drawPath(
            Path()
              ..moveTo(72, 70)
              ..cubicTo(74, 30, 146, 30, 148, 70)
              ..cubicTo(134, 56, 86, 56, 72, 70)
              ..close(),
            pintaPelo);
      case 1:
        canvas.drawArc(const Rect.fromLTWH(68, 30, 84, 70), 3.3, 2.8, true, pintaPelo);
      default:
        canvas.drawPath(
            Path()
              ..moveTo(70, 82)
              ..cubicTo(60, 20, 160, 20, 150, 82)
              ..lineTo(146, 64)
              ..cubicTo(130, 50, 90, 50, 74, 64)
              ..close(),
            pintaPelo);
    }
    canvas.drawOval(cara, contorno);
  }

  @override
  bool shouldRepaint(covariant _Avatar old) => old.jugador.id != jugador.id || old.rareza != rareza;
}
