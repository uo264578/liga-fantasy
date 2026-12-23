import 'dart:convert';

import 'package:motor/motor.dart';
import 'package:test/test.dart';

PartidoLiga _p(int id, int l, int v, DateTime f,
        {EstadoPartidoReal e = EstadoPartidoReal.terminado, int gl = 0, int gv = 0}) =>
    PartidoLiga(id: id, fecha: f, localId: l, visitanteId: v, estado: e, golesLocal: gl, golesVisitante: gv);

Map<String, dynamic> _jugador(int id, String pos, {bool titular = true, bool entra = false, Map<String, num> stats = const {}}) => {
      'athlete': {'id': '$id', 'displayName': 'J$id'},
      'starter': titular,
      'subbedIn': entra,
      'position': {'abbreviation': titular ? pos : 'SUB'},
      'stats': [for (final e in stats.entries) {'name': e.key, 'value': e.value}],
    };

Map<String, dynamic> _evento(String tipo, int segundos, List<int> ids, {int? equipo}) => {
      'type': {'type': tipo},
      'clock': {'value': segundos},
      'team': {'id': '${equipo ?? 0}'},
      'participants': [for (final id in ids) {'athlete': {'id': '$id'}}],
    };

void main() {
  group('Jornadas', () {
    test('usa los bloques de 10 partidos y los ordena por fecha', () {
      final partidos = <PartidoLiga>[];
      // 2 jornadas de 4 equipos (2 partidos cada una); la de ids bajos es la última
      partidos.add(_p(1, 1, 2, DateTime(2027, 1, 10)));
      partidos.add(_p(2, 3, 4, DateTime(2027, 1, 10)));
      partidos.add(_p(3, 1, 3, DateTime(2026, 9, 1)));
      partidos.add(_p(4, 2, 4, DateTime(2026, 12, 20))); // aplazado y jugado más tarde
      final j = agruparEnJornadas(partidos, equiposEnLiga: 4);
      expect(j.map((b) => b.map((p) => p.id).toSet()).toList(), [
        {3, 4},
        {1, 2},
      ]);
    });

    test('si los ids no cuadran, agrupa por fechas', () {
      final partidos = [
        _p(10, 1, 2, DateTime(2026, 9, 1)),
        _p(11, 1, 3, DateTime(2026, 9, 8)),
        _p(12, 3, 4, DateTime(2026, 9, 1)),
        _p(13, 2, 4, DateTime(2026, 9, 8)),
      ];
      final j = agruparEnJornadas(partidos, equiposEnLiga: 4);
      expect(j.map((b) => b.map((p) => p.id).toSet()).toList(), [
        {10, 12},
        {11, 13},
      ]);
    });
  });

  group('Estadísticas de un partido', () {
    // Local (1) 2 - 1 Visitante (2)
    final partido = _p(99, 1, 2, DateTime(2026, 12, 20), gl: 2, gv: 1);
    final resumen = {
      'rosters': [
        {
          'team': {'id': '1'},
          'roster': [
            _jugador(10, 'G', stats: {'saves': 4}),
            _jugador(11, 'CD-L'),
            _jugador(12, 'F', stats: {'totalGoals': 2, 'shotsOnTarget': 3, 'totalShots': 4}),
            _jugador(13, 'SUB', titular: false, entra: true, stats: {'goalAssists': 1}),
            _jugador(14, 'SUB', titular: false),
          ],
        },
        {
          'team': {'id': '2'},
          'roster': [
            _jugador(20, 'G'),
            _jugador(21, 'AM', stats: {'yellowCards': 1, 'redCards': 1}),
            _jugador(22, 'F', stats: {'totalGoals': 1}),
          ],
        },
      ],
      'keyEvents': [
        _evento('substitution', 70 * 60, [13, 12]),
        _evento('red-card', 80 * 60, [21]),
        _evento('penalty---saved', 50 * 60, [22], equipo: 2),
      ],
    };
    final posiciones = {10: Posicion.portero, 11: Posicion.defensa, 12: Posicion.delantero, 20: Posicion.portero};
    final stats = {for (final s in estadisticasDeResumen(resumen, partido, posiciones)) s.jugadorId: s};

    test('en juego: los que siguen en el campo llevan hasta el minuto actual', () {
      final vivo = {
        for (final s in estadisticasDeResumen(resumen, partido, posiciones, minutoActual: 75)) s.jugadorId: s
      };
      expect(vivo[10]!.minutos, 75);
      expect(vivo[12]!.minutos, 70, reason: 'lo cambiaron en el 70');
      expect(vivo[13]!.minutos, 5);
    });

    test('solo cuentan los que jugaron, con sus minutos', () {
      expect(stats.keys.toSet(), {10, 11, 12, 13, 20, 21, 22});
      expect(stats[10]!.minutos, 90);
      expect(stats[12]!.minutos, 70);
      expect(stats[13]!.minutos, 20);
      expect(stats[21]!.minutos, 80);
    });

    test('goles, asistencias, tarjetas, penaltis y goles encajados', () {
      expect(stats[12]!.goles, 2);
      expect(stats[13]!.asistencias, 1);
      expect(stats[21]!.rojas, 1);
      expect(stats[22]!.penaltisFallados, 1);
      expect(stats[10]!.penaltisParados, 1);
      expect(stats[10]!.golesEncajadosEquipo, 1);
      expect(stats[20]!.golesEncajadosEquipo, 2);
    });

    test('la nota premia al goleador y castiga al expulsado', () {
      expect(stats[12]!.nota!, greaterThan(7.5));
      expect(stats[21]!.nota!, lessThan(5.5));
      expect(stats[10]!.nota!, greaterThan(6.5));
    });
  });

  test('nota propia: siempre entre 3 y 10 y 6 para quien no hace nada', () {
    expect(notaPropia(posicion: Posicion.medio, minutos: 90, encajados: 1), 6.0);
    expect(notaPropia(posicion: Posicion.delantero, minutos: 90, goles: 6, asistencias: 3), 10.0);
    expect(notaPropia(posicion: Posicion.defensa, minutos: 90, rojas: 2, golesEnPropia: 3, encajados: 6), 3.0);
  });

  test('precios: el mejor vale 100 y quien no juega 3', () {
    const jugadores = [
      Jugador(id: 1, nombre: 'A', equipoId: 1, equipo: 'X', posicion: Posicion.delantero, precio: 0),
      Jugador(id: 2, nombre: 'B', equipoId: 1, equipo: 'X', posicion: Posicion.delantero, precio: 0),
      Jugador(id: 3, nombre: 'C', equipoId: 1, equipo: 'X', posicion: Posicion.delantero, precio: 0),
    ];
    final precios = calcularPrecios(jugadores, {
      1: [
        const EstadisticasPartido(jugadorId: 1, minutos: 90, goles: 3),
        const EstadisticasPartido(jugadorId: 2, minutos: 90),
      ],
    });
    expect(precios[1], 100);
    expect(precios[2]!, inInclusiveRange(4, 20));
    expect(precios[3], 3);
  });

  test('precios: con los mismos puntos vale más el del mejor equipo', () {
    const jugadores = [
      Jugador(id: 1, nombre: 'Líder', equipoId: 1, equipo: 'X', posicion: Posicion.delantero, precio: 0),
      Jugador(id: 2, nombre: 'Colista', equipoId: 2, equipo: 'Y', posicion: Posicion.delantero, precio: 0),
    ];
    final fuerza = fuerzaEquipos([
      PartidoLiga(
          id: 1,
          fecha: DateTime.utc(2026, 9, 1),
          localId: 1,
          visitanteId: 2,
          estado: EstadoPartidoReal.terminado,
          golesLocal: 2,
          golesVisitante: 0),
    ]);
    expect(fuerza, {1: 1.0, 2: 0.0});
    final precios = calcularPrecios(jugadores, {
      1: [
        const EstadisticasPartido(jugadorId: 1, minutos: 90, goles: 1),
        const EstadisticasPartido(jugadorId: 2, minutos: 90, goles: 1),
      ],
    }, fuerza: fuerza);
    expect(precios[1], 100);
    expect(precios[2]!, lessThan(25));
  });

  group('Datos de la liga', () {
    final datos = DatosLiga(
      temporada: '2026-27',
      generado: DateTime.utc(2026, 12, 21),
      equipos: const [
        EquipoLiga(id: 1, nombre: 'Uno', siglas: 'UNO'),
        EquipoLiga(id: 2, nombre: 'Dos', siglas: 'DOS'),
        EquipoLiga(id: 3, nombre: 'Tres', siglas: 'TRE'),
        EquipoLiga(id: 4, nombre: 'Cuatro', siglas: 'CUA'),
      ],
      jugadores: const [
        Jugador(id: 7, nombre: 'Siete', equipoId: 1, equipo: 'Uno', posicion: Posicion.delantero, precio: 20, dorsal: 7),
        Jugador(id: 8, nombre: 'Ocho', equipoId: 3, equipo: 'Tres', posicion: Posicion.medio, precio: 5),
        Jugador(id: 9, nombre: 'Filial', equipoId: 1, equipo: 'Uno', posicion: Posicion.medio, precio: 3, dorsal: 34),
      ],
      jornadas: [
        [
          _p(1, 1, 2, DateTime.utc(2026, 9, 1), gl: 1),
          _p(2, 3, 4, DateTime.utc(2026, 9, 2), e: EstadoPartidoReal.aplazado),
        ],
      ],
      estadisticas: {
        1: [const EstadisticasPartido(jugadorId: 7, minutos: 90, goles: 1, nota: 8.1)],
      },
    );

    test('primera plantilla: dorsales 1-25 o que ya hayan jugado', () {
      expect(datos.primeraPlantilla.map((j) => j.id), [7]);
    });

    test('puntos de la temporada hasta una fecha', () {
      final todos = datos.puntosTemporada();
      expect(todos[7], const ReglasPuntuacion().calcular(Posicion.delantero, datos.estadisticas[1]!.first).total);
      expect(datos.puntosTemporada(antesDe: DateTime.utc(2026, 9, 1)), isEmpty);
    });

    test('se guarda y se lee igual', () {
      final copia = DatosLiga.fromJson(jsonDecode(jsonEncode(datos.toJson())) as Map<String, dynamic>);
      expect(copia.jugadores.map((j) => j.toString()), datos.jugadores.map((j) => j.toString()));
      expect(copia.estadisticas[1]!.single.nota, 8.1);
      expect(copia.jornadas.first.last.estado, EstadoPartidoReal.aplazado);
    });

    test('un partido aplazado deja pendientes a sus jugadores', () {
      final p = datos.puntosDeJornada(1);
      expect(p.puntosDe(datos.jugadorPorId[7]!), 2 + 4 + 3);
      expect(p.puntosDe(datos.jugadorPorId[8]!), isNull);
      expect(datos.jornadaTerminada(1), isTrue);
    });
  });

  group('En directo', () {
    const equipos = [
      EquipoLiga(id: 1, nombre: 'Uno', siglas: 'UNO'),
      EquipoLiga(id: 2, nombre: 'Dos', siglas: 'DOS'),
    ];
    const jugadores = [
      Jugador(id: 10, nombre: 'Portero', equipoId: 1, equipo: 'Uno', posicion: Posicion.portero, precio: 5, dorsal: 1),
      Jugador(id: 12, nombre: 'Nueve', equipoId: 1, equipo: 'Uno', posicion: Posicion.delantero, precio: 9, dorsal: 9),
      Jugador(id: 20, nombre: 'Otro', equipoId: 2, equipo: 'Dos', posicion: Posicion.portero, precio: 5, dorsal: 1),
    ];
    final ahora = DateTime.utc(2027, 1, 2, 13, 40);
    final inicio = DateTime.utc(2027, 1, 2, 13);
    final anterior = DatosLiga(
      temporada: '2026-27',
      generado: ahora.subtract(const Duration(hours: 1)),
      plantillas: ahora.subtract(const Duration(hours: 2)),
      equipos: equipos,
      jugadores: jugadores,
      jornadas: [
        [PartidoLiga(id: 500, fecha: inicio, localId: 1, visitanteId: 2, estado: EstadoPartidoReal.porJugar)],
      ],
      estadisticas: const {},
    );

    Map<String, dynamic> evento(String estado, int segundos, int gl, int gv) => {
          'id': '500',
          'date': '2027-01-02T13:00Z',
          'status': {
            'clock': segundos,
            'type': {'name': estado == 'in' ? 'STATUS_FIRST_HALF' : 'STATUS_FULL_TIME', 'state': estado, 'completed': estado == 'post'},
          },
          'competitions': [
            {
              'competitors': [
                {'homeAway': 'home', 'score': '$gl', 'team': {'id': '1'}},
                {'homeAway': 'away', 'score': '$gv', 'team': {'id': '2'}},
              ],
            },
          ],
        };
    final resumen = {
      'rosters': [
        {
          'team': {'id': '1'},
          'roster': [_jugador(10, 'G'), _jugador(12, 'F', stats: {'totalGoals': 1})],
        },
        {
          'team': {'id': '2'},
          'roster': [_jugador(20, 'G')],
        },
      ],
      'keyEvents': [],
    };

    Future<(DatosLiga, List<Uri>)> actualizar(DatosLiga d, Map<String, dynamic> ev) async {
      final pedidas = <Uri>[];
      final nuevos = await actualizarDesdeEspn((uri) async {
        pedidas.add(uri);
        if (uri.path.endsWith('/scoreboard')) return jsonEncode({'events': [ev]});
        if (uri.path.endsWith('/summary')) return jsonEncode(resumen);
        throw StateError('no se esperaba $uri');
      }, anterior: d, ligero: true, ahora: ahora);
      return (nuevos, pedidas);
    }

    test('modo ligero: solo pide los días con partidos y guarda puntos provisionales', () async {
      final (datos, pedidas) = await actualizar(anterior, evento('in', 40 * 60, 1, 0));
      expect(pedidas.where((u) => u.path.endsWith('/scoreboard')).map((u) => u.queryParameters['dates']).toSet(),
          {'20270102', '20270101'});
      expect(pedidas.any((u) => u.path.contains('roster') || u.path.endsWith('/teams')), isFalse);
      expect(datos.jornadas[0][0].estado, EstadoPartidoReal.enJuego);
      expect(datos.jornadas[0][0].minuto, 40);
      expect(datos.estadisticas, isEmpty);
      expect(datos.enVivo[500]!.firstWhere((s) => s.jugadorId == 10).minutos, 40);

      final puntos = datos.puntosDeJornada(1);
      final nueve = jugadores[1];
      expect(puntos.puntosDe(nueve), isNull, reason: 'todavía no es definitivo');
      expect(puntos.puntosAhoraDe(nueve), greaterThanOrEqualTo(4));
      expect(puntos.enJuego(nueve), isTrue);

      // El marcador del duelo va con los provisionales y sigue pendiente.
      final r = resolverEnfrentamiento(const Emparejamiento('A', 'B'), {
        'A': [nueve],
        'B': [jugadores[2]],
      }, puntos);
      expect(r.pendiente, isTrue);
      expect(r.puntosLocal, puntos.puntosAhoraDe(nueve));

      // Al terminar, pasan a definitivos.
      final (fin, _) = await actualizar(datos, evento('post', 90 * 60, 1, 0));
      expect(fin.enVivo, isEmpty);
      expect(fin.estadisticas.containsKey(500), isTrue);
      expect(fin.puntosDeJornada(1).puntosDe(nueve), isNotNull);
      final copia = DatosLiga.fromJson(jsonDecode(jsonEncode(datos.toJson())) as Map<String, dynamic>);
      expect(copia.enVivo.keys, [500]);
      expect(copia.plantillas, anterior.plantillas);
    });
  });
}
