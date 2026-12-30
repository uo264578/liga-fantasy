import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liga_fantasy/datos/auto.dart';
import 'package:liga_fantasy/datos/jugadores.dart';
import 'package:liga_fantasy/datos/laliga.dart';
import 'package:liga_fantasy/estado/bots.dart';
import 'package:liga_fantasy/estado/mis_ligas.dart';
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

  group('en directo', () {
    late DatosLiga reales;
    setUp(() => reales = datosLiga);
    tearDown(() => usarDatos(reales));

    /// Los mismos datos, pero con el primer partido de la jornada 1 jugándose.
    DatosLiga conPartidoEnJuego() {
      final p = reales.jornadas[0][0];
      final enJuego = PartidoLiga(
          id: p.id,
          fecha: p.fecha,
          localId: p.localId,
          visitanteId: p.visitanteId,
          estado: EstadoPartidoReal.enJuego,
          golesLocal: p.golesLocal,
          golesVisitante: p.golesVisitante,
          minuto: 60);
      return DatosLiga(
        temporada: reales.temporada,
        generado: reales.generado,
        equipos: reales.equipos,
        jugadores: reales.jugadores,
        jornadas: [
          [enJuego, ...reales.jornadas[0].skip(1)],
          ...reales.jornadas.skip(1),
        ],
        estadisticas: {...reales.estadisticas}..remove(p.id),
        enVivo: {p.id: reales.estadisticas[p.id]!},
      );
    }

    test('los puntos de un partido en juego son provisionales y el duelo sigue pendiente', () {
      usarDatos(conPartidoEnJuego());
      final partido = datosLiga.jornadas[0][0];
      final jugador = jugadorPorId[datosLiga.enVivo[partido.id]!.first.jugadorId]!;
      final p = Partida()..empezar(enDirecto: false);
      p.huecos.clear();
      p.autocompletar();
      p.guardarAlineacion();
      p.empezarJornada();
      expect(p.enJuego(jugador), isTrue);
      expect(p.puntosJugador(jugador), isNotNull, reason: 'provisionales');
      expect(p.desgloseJugador(jugador), isNotNull);
      expect(p.miResultado!.pendiente, p.miAlineacion.any((j) => j.equipoId == partido.localId || j.equipoId == partido.visitanteId) ||
          p.alineacionDe(p.rival!).any((j) => j.equipoId == partido.localId || j.equipoId == partido.visitanteId));
      expect(p.puedeAvanzar, isFalse);
    });

    test('se actualiza solo: cada 2 minutos con partidos y cada hora sin ellos', () async {
      var llamadas = 0;
      var ahora = reales.generado.add(const Duration(minutes: 1));
      final p = MisLigas(reloj: () => ahora);
      final auto = ActualizadorAuto(p, actualizar: ({progreso, ligero = false}) async {
        expect(ligero, isTrue);
        llamadas++;
      });
      await auto.comprobar();
      expect(llamadas, 0, reason: 'los datos son de hace 1 minuto');
      ahora = ahora.add(const Duration(minutes: 30));
      await auto.comprobar();
      expect(llamadas, hayPartidosEn(ahora) ? 1 : 0);

      usarDatos(conPartidoEnJuego());
      expect(hayPartidosEn(ahora), isTrue);
      ahora = ahora.add(const Duration(minutes: 3));
      await auto.comprobar();
      final tras = llamadas;
      expect(tras, greaterThanOrEqualTo(1));
      ahora = ahora.add(const Duration(minutes: 1));
      await auto.comprobar();
      expect(llamadas, tras, reason: 'hace solo 1 minuto');
      ahora = ahora.add(const Duration(minutes: 2));
      await auto.comprobar();
      expect(llamadas, tras + 1);
    });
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

    test('con cuenta de correo se recuperan las ligas y el 11 en otro móvil', () async {
      SharedPreferences.setMockInitialValues({});
      final servidorAna = ServidorMemoria('uid-ana');
      final ana = MisLigas(servidor: servidorAna);
      await ana.cargar();
      final luis = MisLigas(servidor: servidorAna.otro('uid-luis'));
      await luis.registrarse('luis@ejemplo.com', 'secreta1');
      await ana.registrarse('Ana@Ejemplo.com', 'secreta1');
      expect(ana.correo, 'ana@ejemplo.com');
      final amigos = await ana.crearAmigos(nombreLiga: 'Amigos', miNombre: 'Ana');
      await luis.unirseAmigos(amigos.online!.codigo, 'Luis');
      await amigos.empezarLigaOnline();
      amigos.autocompletar();
      amigos.guardarAlineacion();
      await Future<void>.delayed(Duration.zero);
      final publica = await ana.unirsePublica('Ana');
      expect(publica.esPublica, isTrue);
      ana.empezarLocal(directo: true);
      expect(ana.ligas, hasLength(3));
      expect(ana.empezarLocal(directo: true), same(ana.deModo(ModoLiga.maquina)), reason: 'solo una contra la máquina');

      // Se guardan en el móvil: al abrir la app siguen ahí.
      await Future<void>.delayed(Duration.zero);
      final otraVez = MisLigas(servidor: servidorAna);
      await otraVez.cargar();
      expect(otraVez.ligas.map((p) => p.modo).toSet(), {ModoLiga.amigos, ModoLiga.publica, ModoLiga.maquina});
      expect(otraVez.conCodigo(amigos.online!.codigo)!.guardada, amigos.guardada);

      // Móvil nuevo (sin nada guardado): contraseña mala y luego la buena.
      SharedPreferences.setMockInitialValues({});
      final nuevo = MisLigas(servidor: servidorAna.otro('uid-movil-nuevo'));
      await nuevo.cargar();
      await expectLater(nuevo.iniciarSesion('ana@ejemplo.com', 'mala'), throwsA(isA<ErrorServidor>()));
      expect(nuevo.ligas, isEmpty);
      await nuevo.iniciarSesion('ana@ejemplo.com', 'secreta1');
      expect(nuevo.ligas.map((p) => p.online?.codigo).toSet(), {amigos.online!.codigo, publica.online!.codigo},
          reason: 'las online sí; la de la máquina es de cada móvil');
      final recuperada = nuevo.conCodigo(amigos.online!.codigo)!;
      expect(recuperada.miUid, 'uid-ana');
      expect(recuperada.yo, 'Ana');
      expect(recuperada.empezada, isTrue);
      expect(recuperada.guardada, amigos.guardada, reason: 'recupera el 11 guardado');

      // Y después del cierre ve lo mismo que en el móvil de siempre.
      final despues = amigos.cierre!.add(const Duration(minutes: 5));
      servidorAna.ahora = () => despues;
      amigos.reloj = () => despues;
      recuperada.reloj = () => despues;
      (recuperada.servidor! as ServidorMemoria).ahora = () => despues;
      await amigos.sincronizar();
      await recuperada.sincronizar();
      expect(recuperada.cerradas, amigos.cerradas);
      expect(recuperada.album, amigos.album);

      // Cerrar sesión: dejan de verse las ligas online en ese móvil.
      await nuevo.cerrarSesion();
      expect(nuevo.ligas, isEmpty);
      expect(nuevo.conCuenta, isFalse);

    });

    test('liga pública: entra cualquiera hasta que empieza; con impares uno descansa', () async {
      final s = ServidorMemoria('a');
      final ahora = DateTime.now();
      s.ahora = () => ahora;
      final jugadores = [for (final n in ['A', 'B', 'C']) Partida(servidor: s.otro('uid-$n'))..reloj = () => ahora];
      for (final (i, p) in jugadores.indexed) {
        await p.unirseAPublicaOnline(['Ana', 'Bea', 'Cris'][i]);
      }
      final codigo = jugadores.first.online!.codigo;
      expect(jugadores.every((p) => p.online!.codigo == codigo), isTrue);
      for (final p in jugadores) {
        await p.sincronizar();
        expect(p.empezada, isTrue, reason: 'sin sala de espera');
      }
      final a = jugadores.first;
      expect(a.participantes, ['Ana', 'Bea', 'Cris']);
      expect(a.rivalProvisional, isTrue);
      // Con 3, en cada jornada uno descansa; en una vuelta, cada uno una vez.
      final descansan = {for (var j = 1; j <= 3; j++) a.calendario!.jornada(j).descansa};
      expect(descansan, {'Ana', 'Bea', 'Cris'});
      for (final p in jugadores) {
        p.autocompletar();
        p.guardarAlineacion();
      }
      await Future<void>.delayed(Duration.zero);
      // Empieza la jornada: ya no entra nadie y los rivales son fijos.
      final despues = a.cierre!.add(const Duration(minutes: 1));
      s.ahora = () => despues;
      for (final p in jugadores) {
        p.reloj = () => despues;
        (p.servidor! as ServidorMemoria).ahora = () => despues;
        await p.sincronizar();
        expect(p.cerrada, isTrue);
        expect(p.rivalProvisional, isFalse);
      }
      final tarde = Partida(servidor: s.otro('uid-tarde'))..reloj = () => despues;
      (tarde.servidor! as ServidorMemoria).ahora = () => despues;
      await tarde.unirseAPublicaOnline('Tarde');
      expect(tarde.online!.codigo, isNot(codigo), reason: 'la otra ya había empezado');
      expect(tarde.textoRival, 'Esperando rivales');
      expect(a.cerradas[1]!.keys.toSet(), {'Ana', 'Bea', 'Cris'});
      expect(a.resultadosDe(1), hasLength(1));
    });

    test('foto de la semana: subir, votar y la ganadora sale la semana siguiente', () async {
      final s = ServidorMemoria('uid-ana');
      final ana = Partida(servidor: s);
      final luis = Partida(servidor: s.otro('uid-luis'));
      final eva = Partida(servidor: s.otro('uid-eva'));
      await ana.crearLigaOnline(nombreLiga: 'Memes', miNombre: 'Ana');
      await luis.unirseOnline(ana.online!.codigo, 'Luis');
      await eva.unirseOnline(ana.online!.codigo, 'Eva');
      await ana.empezarLigaOnline();
      final todos = [ana, luis, eva];
      for (final p in todos) {
        await p.sincronizar();
      }
      final semana = ana.semanaActual;
      expect(ana.finVotacion, ana.online!.cierres[semana + 1]);
      await ana.subirFoto(Uint8List.fromList([1, 2, 3]));
      await luis.subirFoto(Uint8List.fromList([4, 5, 6]));
      await luis.subirFoto(Uint8List.fromList([7]));
      await expectLater(luis.subirFoto(Uint8List.fromList([8])), throwsA(isA<ErrorServidor>()));
      await eva.cargarFotos();
      expect(eva.fotosVisibles, hasLength(3));
      final deAna = eva.fotosVisibles.firstWhere((f) => f.uid == 'uid-ana');
      final deLuis = eva.fotosVisibles.firstWhere((f) => f.uid == 'uid-luis');
      await expectLater(ana.votarFoto(deAna.id), throwsA(isA<ErrorServidor>()), reason: 'la tuya no');
      await eva.votarFoto(deAna.id);
      await luis.votarFoto(deAna.id);
      await ana.votarFoto(deLuis.id);
      expect(eva.miVoto, deAna.id);
      // Eva denuncia una de Luis: ella ya no la ve.
      final otraDeLuis = eva.fotosVisibles.firstWhere((f) => f.uid == 'uid-luis' && f.id != deLuis.id);
      await eva.denunciarFoto(otraDeLuis.id);
      expect(eva.fotosVisibles.map((f) => f.id), isNot(contains(otraDeLuis.id)));
      expect(ana.fotoDeLaSemana, isNull, reason: 'todavía no ha acabado la semana');

      // Empieza la jornada siguiente: gana la de Ana y sale en el inicio.
      final despues = ana.finVotacion!.add(const Duration(minutes: 1));
      s.ahora = () => despues;
      for (final p in todos) {
        p.reloj = () => despues;
        (p.servidor! as ServidorMemoria).ahora = () => despues;
        await p.cargarFotos();
      }
      expect(ana.semanaActual, semana + 1);
      expect(luis.fotoDeLaSemana?.id, deAna.id);
      expect(luis.semanaAnterior!.votosDe(deAna.id), 2);
      await expectLater(eva.votarFoto(deLuis.id), throwsA(isA<ErrorServidor>()), reason: 'votación cerrada');
      expect(eva.fotosVisibles, isEmpty, reason: 'semana nueva, sin fotos');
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

    final misLigas = MisLigas();
    await misLigas.cargar();
    await tester.pumpWidget(LigaFantasyApp(misLigas));
    for (final m in ModoLiga.values) {
      expect(find.text(m.titulo), findsOneWidget);
    }
    await tester.tap(find.text('Modo prueba'));
    await tester.pumpAndSettle();
    final partida = misLigas.ligas.single;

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
