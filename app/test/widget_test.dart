import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:liga_fantasy/datos/jugadores.dart';
import 'package:liga_fantasy/estado/bots.dart';
import 'package:liga_fantasy/estado/partida.dart';
import 'package:liga_fantasy/estado/simulador.dart';
import 'package:liga_fantasy/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('el catálogo tiene ids únicos y jugadores de todas las posiciones', () {
    expect(catalogo.map((j) => j.id).toSet(), hasLength(catalogo.length));
    for (final p in Posicion.values) {
      expect(catalogo.where((j) => j.posicion == p).length, greaterThan(15));
    }
  });

  test('las alineaciones automáticas siempre son válidas', () {
    final azar = Random(1);
    for (var i = 0; i < 300; i++) {
      final presupuesto = 120 + azar.nextInt(200);
      final once = alineacionAleatoria(presupuesto, azar);
      expect(erroresAlineacion(once, presupuesto), isEmpty, reason: '$once');
    }
  });

  test('la simulación es siempre igual para la misma jornada', () {
    final a = simularJornada(42, 3), b = simularJornada(42, 3);
    expect(a.partidos.length, 10);
    expect({for (final e in a.puntos.entries) e.key: e.value.total},
        {for (final e in b.puntos.entries) e.key: e.value.total});
  });

  test('jugar varias jornadas actualiza clasificación y presupuesto', () {
    final p = Partida();
    for (var n = 1; n <= 9; n++) {
      p.autocompletar();
      expect(p.errores, isEmpty);
      p.jugarJornada();
      expect(p.jugada, isTrue);
      p.siguienteJornada();
    }
    final tabla = p.tabla;
    expect(tabla.every((f) => f.jugados == 9), isTrue);
    final yo = tabla.firstWhere((f) => f.participante == Partida.yo);
    expect(p.presupuesto(Partida.yo), 200 + yo.puntos * 5);
  });

  testWidgets('la app arranca y se puede jugar una jornada', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final partida = Partida();
    await partida.cargar();
    await tester.pumpWidget(LigaFantasyApp(partida));
    expect(find.text('Jornada 1'), findsOneWidget);
    expect(find.text('Rellenar'), findsOneWidget);

    await tester.tap(find.text('Rellenar'));
    await tester.pumpAndSettle();
    expect(partida.miAlineacion, hasLength(11));

    await tester.tap(find.text('Jugar jornada'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Siguiente jornada'), findsOneWidget);

    await tester.tap(find.text('Álbum').last);
    await tester.pumpAndSettle();
    expect(find.text('Equipos completos'), findsOneWidget);

    await tester.tap(find.text('Clasificación'));
    await tester.pumpAndSettle();
    expect(find.text('Jugador'), findsOneWidget);
  });

  test('jugar una jornada desbloquea los 11 cromos y el álbum suma presupuesto', () {
    final p = Partida();
    p.autocompletar();
    final ids = p.miAlineacion.map((j) => j.id).toSet();
    p.jugarJornada();
    expect(p.album[Partida.yo], ids);
    expect(p.nuevosCromos.toSet(), ids);
    expect(p.album.length, Partida.amigos.length);

    // Simula tener completo un equipo entero.
    p.album[Partida.yo]!.addAll(Partida.jugadoresPorEquipo[1]!);
    final fila = p.tabla.firstWhere((f) => f.participante == Partida.yo);
    final extra = p.estadoAlbum(Partida.yo).millonesExtra;
    expect(extra, greaterThanOrEqualTo(10));
    expect(p.presupuesto(Partida.yo), 200 + fila.puntos * 5 + extra);
  });
}
