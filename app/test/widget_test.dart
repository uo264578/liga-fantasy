import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:liga_fantasy/datos/jugadores.dart';
import 'package:liga_fantasy/datos/laliga.dart';
import 'package:liga_fantasy/estado/bots.dart';
import 'package:liga_fantasy/estado/partida.dart';
import 'package:liga_fantasy/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    usarDatos(DatosLiga.fromJson(jsonDecode(File('assets/laliga.json').readAsStringSync()) as Map<String, dynamic>));
  });

  test('los datos reales tienen 20 equipos, 38 jornadas y jugadores de todas las posiciones', () {
    expect(datosLiga.equipos, hasLength(20));
    expect(datosLiga.jornadas, hasLength(38));
    expect(datosLiga.jornadaTerminada(1), isTrue);
    for (final p in Posicion.values) {
      expect(catalogo.where((j) => j.posicion == p).length, greaterThan(40));
    }
  });

  test('las alineaciones automáticas siempre son válidas', () {
    final azar = Random(1);
    for (var i = 0; i < 300; i++) {
      final presupuesto = 100 + azar.nextInt(150);
      final once = alineacionAleatoria(presupuesto, azar);
      expect(erroresAlineacion(once, presupuesto), isEmpty, reason: '$once');
    }
  });

  test('repetición: jugar 9 jornadas reales actualiza clasificación y presupuesto', () {
    final p = Partida()..empezar(enDirecto: false);
    for (var n = 1; n <= 9; n++) {
      p.autocompletar();
      expect(p.errores, isEmpty);
      p.guardarAlineacion();
      p.empezarJornada();
      expect(p.cerrada, isTrue);
      expect(p.miResultado!.pendiente, isFalse);
      expect(p.puedeAvanzar, isTrue);
      p.siguienteJornada();
    }
    final tabla = p.tabla;
    expect(tabla.every((f) => f.jugados == 9), isTrue);
    expect(tabla.map((f) => f.puntosFantasyAFavor).reduce(max), greaterThan(0));
    final yo = tabla.firstWhere((f) => f.participante == Partida.tu);
    expect(p.presupuesto(Partida.tu),
        Partida.config.presupuestoInicial + yo.puntos * Partida.config.millonesPorPuntoLiga + p.estadoAlbum(Partida.tu).millonesExtra);
  });

  test('solo son alineables los de la primera plantilla', () {
    expect(catalogo.length, lessThan(datosLiga.jugadores.length));
    for (final j in catalogo.where((j) => j.dorsal != null && j.dorsal! > 25)) {
      expect(puntosTemporada.containsKey(j.id) || datosLiga.estadisticas.values.any((l) => l.any((s) => s.jugadorId == j.id)),
          isTrue, reason: j.nombre);
    }
  });

  test('guardar el 11 no da cromos; se puede cambiar hasta que empieza la jornada', () {
    final p = Partida()..empezar(enDirecto: false);
    p.autocompletar();
    final primero = p.miAlineacion.map((j) => j.id).toSet();
    p.guardarAlineacion();
    expect(p.hayCambios, isFalse);
    expect(p.album[Partida.tu] ?? const {}, isEmpty);
    // Cambiar un jugador y no guardar: al empezar se juega el guardado.
    p.ponerJugador(Posicion.delantero, 0, null);
    expect(p.hayCambios, isTrue);
    p.autocompletar();
    p.empezarJornada();
    expect(p.cerradas[1]![Partida.tu]!.toSet(), primero);
    expect(p.miAlineacion.map((j) => j.id).toSet(), primero);
  });

  test('empezar la jornada desbloquea los 11 cromos', () {
    final p = Partida()..empezar(enDirecto: false);
    p.autocompletar();
    final ids = p.miAlineacion.map((j) => j.id).toSet();
    p.guardarAlineacion();
    p.empezarJornada();
    expect(p.album[Partida.tu], ids);
    expect(p.nuevosCromos.toSet(), ids);
    expect(p.album.length, Partida.amigosDePrueba.length);
  });

  test('en directo no se puede avanzar hasta que termina la jornada real', () {
    final p = Partida()..empezar(enDirecto: true);
    expect(p.jornadaLaLiga, greaterThanOrEqualTo(datosLiga.jornadaEnCurso));
    p.autocompletar();
    p.guardarAlineacion();
    p.empezarJornada();
    expect(p.puedeAvanzar, datosLiga.jornadaTerminada(p.jornadaLaLiga));
  });

  group('liga online', () {
    test('crear, unirse, empezar, guardar en cada móvil y ver los 11 al empezar la jornada', () async {
      final servidorAna = ServidorMemoria('uid-ana');
      final servidorLuis = servidorAna.otro('uid-luis');
      final ana = Partida(servidor: servidorAna);
      final luis = Partida(servidor: servidorLuis);

      await ana.crearLigaOnline(nombreLiga: 'Amigos', miNombre: 'Ana');
      expect(ana.esOnline, isTrue);
      expect(ana.empezada, isFalse);
      expect(ana.soyCreador, isTrue);
      await luis.unirseOnline(ana.online!.codigo, 'Luis');
      expect(luis.soyCreador, isFalse);
      expect(luis.online!.participantes, ['Ana', 'Luis']);

      await ana.empezarLigaOnline();
      expect(ana.empezada, isTrue);
      await luis.sincronizar();
      expect(luis.empezada, isTrue);
      expect(luis.inicio, ana.inicio);
      expect(luis.rival, 'Ana');
      expect(ana.rival, 'Luis');
      final cierre = ana.cierre!;
      expect(cierre, luis.cierre);

      // Antes del cierre: cada uno guarda su 11 y no ve el del otro.
      ana.autocompletar();
      ana.guardarAlineacion();
      await Future<void>.delayed(Duration.zero);
      expect(ana.pendienteSubir, isFalse);
      luis.autocompletar();
      luis.guardarAlineacion();
      await Future<void>.delayed(Duration.zero);
      await luis.sincronizar();
      expect(luis.cerrada, isFalse);
      final onceAna = ana.guardada!.toSet();
      final onceLuis = luis.guardada!.toSet();

      // Empieza la jornada: los dos ven los dos 11 y se desbloquean los cromos.
      DateTime despues() => cierre.add(const Duration(minutes: 5));
      servidorAna.ahora = despues;
      servidorLuis.ahora = despues;
      ana.reloj = despues;
      luis.reloj = despues;
      await ana.sincronizar();
      await luis.sincronizar();
      expect(ana.cerrada, isTrue);
      expect(luis.cerrada, isTrue);
      expect(ana.cerradas[1]!['Luis']!.toSet(), onceLuis);
      expect(luis.cerradas[1]!['Ana']!.toSet(), onceAna);
      expect(luis.album['Luis'], onceLuis);
      expect(luis.album['Ana'], onceAna);
      // Ya no se puede subir otro 11 para esta jornada.
      await expectLater(servidorLuis.guardarAlineacion(luis.online!, luis.jornadaLaLiga, [1]), throwsA(isA<ErrorServidor>()));
    });

    test('un 11 que no cabe en el presupuesto no puntúa', () async {
      final s = ServidorMemoria('a');
      final a = Partida(servidor: s);
      final b = Partida(servidor: s.otro('b'));
      await a.crearLigaOnline(nombreLiga: 'X', miNombre: 'A');
      await b.unirseOnline(a.online!.codigo, 'B');
      await a.empezarLigaOnline();
      await b.sincronizar();
      // B sube a mano un 11 carísimo (como si hubiera hecho trampa).
      final caros = [...catalogo]..sort((x, y) => y.precio.compareTo(x.precio));
      final trampa = <int>[];
      for (final (pos, n) in [(Posicion.portero, 1), (Posicion.defensa, 4), (Posicion.medio, 3), (Posicion.delantero, 3)]) {
        trampa.addAll(caros.where((j) => j.posicion == pos).take(n).map((j) => j.id));
      }
      await s.otro('b').guardarAlineacion(b.online!, b.jornadaLaLiga, trampa);
      final despues = a.cierre!.add(const Duration(minutes: 1));
      s.ahora = () => despues;
      a.reloj = () => despues;
      await a.sincronizar();
      expect(a.cerradas[1]!['B'], isEmpty);
      expect(a.cerradas[1]!['A'], isEmpty, reason: 'A no guardó 11');
    });
  });

  testWidgets('la app arranca, se elige modo y se guarda el 11 y se juega una jornada', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final partida = Partida();
    await partida.cargar();
    await tester.pumpWidget(LigaFantasyApp(partida));
    expect(find.text('Repetir la temporada'), findsOneWidget);
    await tester.tap(find.text('Repetir la temporada'));
    await tester.pumpAndSettle();

    expect(find.text('Jornada 1'), findsOneWidget);
    await tester.tap(find.text('Rellenar'));
    await tester.pumpAndSettle();
    expect(partida.miAlineacion, hasLength(11));

    await tester.tap(find.text('Guardar 11'));
    await tester.pumpAndSettle();
    expect(find.text('Guardado'), findsOneWidget);
    expect(partida.album[Partida.tu] ?? const {}, isEmpty);

    await tester.tap(find.text('Jornada').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jugar jornada'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Siguiente jornada'), findsOneWidget);

    final historial = find.text('Resultados y alineaciones anteriores');
    await tester.scrollUntilVisible(historial, 300);
    tester
        .widget<ButtonStyleButton>(
            find.ancestor(of: historial, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)))
        .onPressed!();
    await tester.pumpAndSettle();
    expect(find.textContaining('Jornada 1'), findsWidgets);
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu 11 ·'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Normas'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Todos empiezan con 100 M.'), 300);
    expect(find.text('Todos empiezan con 100 M.'), findsOneWidget);

    await tester.tap(find.text('Álbum').last);
    await tester.pumpAndSettle();
    expect(find.text('Equipos completos'), findsOneWidget);

    await tester.tap(find.text('Clasificación'));
    await tester.pumpAndSettle();
    expect(find.text('Jugador'), findsOneWidget);
  });
}
