import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';

import '../estado/partida.dart';
import '../main.dart';

/// Las normas del juego. Los números salen de la configuración, así que si
/// se cambia algo (presupuesto, puntos...) aquí aparece ya cambiado.
class PantallaNormas extends StatelessWidget {
  const PantallaNormas({super.key});

  @override
  Widget build(BuildContext context) {
    const cfg = Partida.config;
    const album = Partida.reglasAlbum;
    const r = Partida.reglas;
    String mas(int n) => n > 0 ? '+$n' : '$n';
    String porPosicion(Map<Posicion, int> m) =>
        Posicion.values.map((p) => '${p.abreviatura} ${mas(m[p] ?? 0)}').join(' · ');

    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
      Text('Normas', style: titulo.copyWith(fontSize: 26)),
      const SizedBox(height: 4),
      const Text('Fantasy de LaLiga: cada jornada te enfrentas a un rival con tu 11 y suman los puntos '
          'que hagan esos futbolistas en sus partidos de verdad.',
          style: TextStyle(color: Colors.white70)),
      _Seccion('La liga', Icons.emoji_events, [
        'Cada jornada juegas un duelo contra otro equipo de tu liga. Si sois impares, cada jornada descansa uno.',
        'Gana el duelo quien sume más puntos con su 11: victoria ${cfg.puntosVictoria} puntos, '
            'empate ${cfg.puntosEmpate}, derrota ${cfg.puntosDerrota}.',
        'Se juegan varias vueltas y el siguiente rival no se sabe hasta que acaba la jornada anterior.',
        'Desempate en la clasificación: los puntos fantasy conseguidos en total.',
        'Puedes jugar varias ligas a la vez. Cada una tiene su presupuesto, su álbum y su 11.',
      ]),
      _Seccion('Modos', Icons.groups, [
        'Liga con amigos: uno crea la liga y los demás se unen con su código. Empieza cuando la '
            'empieza quien la creó, en la próxima jornada de LaLiga.',
        'Liga pública: contra gente que no conoces, hasta ${LigaOnline.maxPublica} equipos. Te metemos en una '
            'que empieza en la próxima jornada; puede entrar gente hasta que empieza, así que el rival de la '
            'primera jornada no es fijo hasta entonces.',
        'Contra la máquina: tú contra 9 rivales que eligen su 11 al azar, en directo.',
        'Modo prueba (temporal): desde la jornada 1, con los partidos ya jugados, para probar el juego.',
        'En las ligas online nadie ve el 11 de los demás hasta que empieza la jornada. Necesitas una '
            'cuenta con tu correo: con ella recuperas tus ligas en otro móvil o navegador.',
      ]),
      _Seccion('Foto de la semana', Icons.photo_library, [
        'En las ligas online cada uno puede subir hasta ${SemanaFotos.maxPorPersona} fotos o memes por jornada y votar '
            'su favorita de los demás (un voto, que puedes cambiar).',
        'Se vota hasta que empieza la siguiente jornada. La más votada sale en el inicio y arriba de la '
            'pestaña Jornada durante la semana siguiente. Si empatan, gana la que se subió antes.',
        'Sube solo cosas que todos puedan ver. Si una foto no debería estar, denúnciala: tú dejas de verla '
            'y con varias denuncias se oculta para todos.',
      ]),
      _Seccion('Tu 11', Icons.sports_soccer, [
        '1 portero, de 3 a 5 defensas, de 3 a 5 medios y de 1 a 3 delanteros: '
            '${formacionesValidas.map((f) => f.nombre).join(', ')}.',
        'Cada jornada eliges un 11 nuevo sin pasarte del presupuesto. No hay mercado ni suplentes: '
            'si un jugador no juega, suma 0.',
        'Puedes llevar a los mismos jugadores que tus rivales.',
        'Solo se pueden alinear jugadores de la primera plantilla (dorsal del 1 al 25 o que ya hayan jugado en Liga).',
        'Guarda tu 11 y cámbialo las veces que quieras hasta que empiece el primer partido de la jornada. '
            'Entonces se juega el último 11 guardado. Si no guardaste ninguno, sumas 0.',
      ]),
      _Seccion('Presupuesto', Icons.account_balance_wallet, [
        'Todos empiezan con ${cfg.presupuestoInicial} M.',
        'Cada punto de liga que consigues suma ${cfg.millonesPorPuntoLiga} M para las siguientes jornadas '
            '(una victoria: +${cfg.puntosVictoria * cfg.millonesPorPuntoLiga} M).',
        'El álbum también da millones (mira más abajo).',
      ]),
      _Seccion('Precios', Icons.sell, [
        'Los precios son fijos y salen de los puntos que lleva cada jugador en la temporada y de lo bueno '
            'que es su equipo: con los mismos puntos, uno del líder vale unas 5 o 6 veces más que uno del último.',
        'El mejor vale 100 M y el que no ha jugado, 3 M. Hay muy pocos jugadores caros, así que tendrás que '
            'combinar alguna estrella con jugadores de equipos más flojos.',
      ]),
      _Tabla('Puntuación de cada jugador', [
        ('Jugar menos de 60 minutos', mas(r.jugarPoco)),
        ('Jugar 60 minutos o más', mas(r.jugar60)),
        ('Gol', porPosicion(r.gol)),
        ('Asistencia', mas(r.asistencia)),
        ('Portería a cero (60 min o más)', porPosicion(r.porteriaACero)),
        ('Cada 2 goles encajados (POR y DEF)', mas(r.cadaDosGolesEncajados)),
        ('Cada 3 paradas (POR)', mas(r.cadaTresParadas)),
        ('Penalti parado', mas(r.penaltiParado)),
        ('Penalti fallado', mas(r.penaltiFallado)),
        ('Penalti cometido', mas(r.penaltiCometido)),
        ('Gol en propia', mas(r.golEnPropia)),
        ('Amarilla', mas(r.amarilla)),
        ('Roja', mas(r.roja)),
        ('Nota 8,5 o más', mas(r.puntosPorNota(8.5))),
        ('Nota 8 a 8,4', mas(r.puntosPorNota(8.0))),
        ('Nota 7,5 a 7,9', mas(r.puntosPorNota(7.5))),
        ('Nota 7 a 7,4', mas(r.puntosPorNota(7.0))),
        ('Nota 5 a 5,9', mas(r.puntosPorNota(5.0))),
        ('Nota menos de 5', mas(r.puntosPorNota(4.9))),
      ]),
      _Seccion('La nota', Icons.star_half, [
        'La nota (de 3 a 10) la calcula el juego con las estadísticas del partido: goles, asistencias, tiros, '
            'paradas, portería a cero o goles encajados, tarjetas, faltas, fueras de juego y el resultado.',
        'Todos empiezan en 6. Si alguien juega menos de 30 minutos, su nota se acerca a 6.',
      ]),
      _Seccion('Partidos aplazados', Icons.event_busy, [
        'Si se aplaza un partido, el duelo queda pendiente hasta que se juegue. Entonces se suman los puntos '
            'y se decide quién gana.',
        'Mientras tanto, la liga sigue con normalidad.',
      ]),
      _Seccion('Álbum de cromos', Icons.collections_bookmark, [
        'Cuando empieza una jornada, los 11 jugadores de tu 11 pasan a tu álbum.',
        'Con ${album.cromosPorEquipo} cromos de un equipo, lo completas y ganas +${album.millonesPorEquipo} M '
            'para siempre.',
        'Si completas todos los equipos: +${album.millonesAlbumCompleto} M más.',
      ]),
      _Seccion('Datos', Icons.cloud_download, [
        'Plantillas, partidos y estadísticas reales de la temporada actual. '
            'Con la app abierta se actualizan solos: cada 2 minutos si hay partidos jugándose y cada hora si no.',
        'Durante un partido ves los puntos provisionales (con borde rojo). Cuentan cuando termina.',
        'Las cartas usan dibujos genéricos y escudos inventados, no fotos ni escudos oficiales.',
      ]),
    ]);
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.titulo_, this.icono, this.puntos);
  final String titulo_;
  final IconData icono;
  final List<String> puntos;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: colorPanel, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icono, color: colorOro, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text(titulo_, style: titulo.copyWith(fontSize: 19, color: colorOro))),
          ]),
          const SizedBox(height: 6),
          for (final t in puntos)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('•  ', style: TextStyle(color: colorOro)),
                Expanded(child: Text(t)),
              ]),
            ),
        ]),
      );
}

class _Tabla extends StatelessWidget {
  const _Tabla(this.titulo_, this.filas);
  final String titulo_;
  final List<(String, String)> filas;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: colorPanel, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.scoreboard, color: colorOro, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text(titulo_, style: titulo.copyWith(fontSize: 19, color: colorOro))),
          ]),
          const SizedBox(height: 6),
          for (final (i, (concepto, valor)) in filas.indexed)
            Container(
              color: i.isEven ? Colors.white.withValues(alpha: 0.04) : null,
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
              child: Row(children: [
                Expanded(child: Text(concepto)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(valor,
                      textAlign: TextAlign.right, style: titulo.copyWith(fontSize: 15, color: Colors.white)),
                ),
              ]),
            ),
        ]),
      );
}
