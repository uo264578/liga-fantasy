import 'dart:convert';
import 'dart:io';

import 'package:motor/motor.dart';
import 'package:test/test.dart';

var _siguienteId = 1;
Jugador _j(Posicion p, {int precio = 10, int equipoId = 1}) => Jugador(
      id: _siguienteId++,
      nombre: 'J$_siguienteId',
      equipoId: equipoId,
      equipo: 'Equipo $equipoId',
      posicion: p,
      precio: precio,
    );

List<Jugador> _once(int d, int m, int f, {int precio = 10, int equipoId = 1}) => [
      _j(Posicion.portero, precio: precio, equipoId: equipoId),
      for (var i = 0; i < d; i++) _j(Posicion.defensa, precio: precio, equipoId: equipoId),
      for (var i = 0; i < m; i++) _j(Posicion.medio, precio: precio, equipoId: equipoId),
      for (var i = 0; i < f; i++) _j(Posicion.delantero, precio: precio, equipoId: equipoId),
    ];

void main() {
  group('Puntuación', () {
    const reglas = ReglasPuntuacion();

    test('si no juega suma 0', () {
      final p = reglas.calcular(
          Posicion.delantero, const EstadisticasPartido(jugadorId: 1, goles: 0, nota: 9.0));
      expect(p.total, 0);
    });

    test('el gol vale más cuanto más atrás juegas', () {
      int gol(Posicion pos) => reglas
          .calcular(pos, const EstadisticasPartido(jugadorId: 1, minutos: 30, goles: 1, golesEncajadosEquipo: 1))
          .total;
      expect(gol(Posicion.delantero), 1 + 4);
      expect(gol(Posicion.medio), 1 + 5);
      expect(gol(Posicion.defensa), 1 + 6);
      expect(gol(Posicion.portero), 1 + 10);
    });

    test('portería a cero solo con 60 minutos', () {
      const completo = EstadisticasPartido(jugadorId: 1, minutos: 90);
      const poco = EstadisticasPartido(jugadorId: 1, minutos: 45);
      expect(reglas.calcular(Posicion.defensa, completo).total, 2 + 3);
      expect(reglas.calcular(Posicion.defensa, poco).total, 1);
    });

    test('goles encajados y paradas del portero', () {
      const e = EstadisticasPartido(jugadorId: 1, minutos: 90, golesEncajadosEquipo: 4, paradas: 7);
      // +2 jugar, -2 por 4 goles, +2 por 6 paradas
      expect(reglas.calcular(Posicion.portero, e).total, 2);
      // A un delantero los goles encajados no le restan
      expect(reglas.calcular(Posicion.delantero, e).total, 2);
    });

    test('tarjetas, penaltis, gol en propia y nota', () {
      const e = EstadisticasPartido(
        jugadorId: 1,
        minutos: 70,
        golesEncajadosEquipo: 1,
        amarillas: 1,
        rojas: 1,
        penaltisFallados: 1,
        golesEnPropia: 1,
        nota: 4.5,
      );
      expect(reglas.calcular(Posicion.medio, e).total, 2 - 1 - 3 - 2 - 2 - 2);
    });
  });

  group('Alineación', () {
    test('hay 7 formaciones válidas', () {
      expect(formacionesValidas.map((f) => f.nombre).toSet(),
          {'3-4-3', '3-5-2', '4-3-3', '4-4-2', '4-5-1', '5-3-2', '5-4-1'});
    });

    test('un 4-3-3 dentro del presupuesto es válido', () {
      final once = _once(4, 3, 3, precio: 18);
      expect(erroresAlineacion(once, 200), isEmpty);
      expect(formacionDe(once)?.nombre, '4-3-3');
    });

    test('pasarse del presupuesto da error', () {
      final once = _once(4, 3, 3, precio: 19); // 209 M
      expect(erroresAlineacion(once, 200).single, contains('presupuesto'));
    });

    test('formaciones no permitidas', () {
      expect(erroresAlineacion(_once(2, 5, 3), 999), isNotEmpty); // 2 defensas
      expect(erroresAlineacion(_once(3, 3, 4), 999), isNotEmpty); // 4 delanteros
      expect(erroresAlineacion(_once(5, 5, 0), 999), isNotEmpty); // sin delantero
      expect(formacionDe(_once(2, 5, 3)), isNull);
    });

    test('dos porteros o un jugador repetido', () {
      final dosPorteros = [..._once(4, 3, 2), _j(Posicion.portero)];
      expect(erroresAlineacion(dosPorteros, 999).join(), contains('portero'));
      final once = _once(4, 3, 3);
      final repetido = [...once.take(10), once[9]];
      expect(erroresAlineacion(repetido, 999).join(), contains('repetido'));
    });
  });

  group('Calendario', () {
    final amigos = ['Pedro', 'Jose', 'Ana', 'Luis', 'Marta', 'Sara', 'Dani', 'Lucía', 'Iker', 'Nora'];

    test('en cada vuelta todos se enfrentan una vez con todos', () {
      final cal = Calendario(amigos, 1234);
      expect(cal.jornadasPorVuelta, 9);
      for (var vuelta = 0; vuelta < 3; vuelta++) {
        final parejas = <String>{};
        for (var n = 1; n <= 9; n++) {
          final j = cal.jornada(vuelta * 9 + n);
          expect(j.emparejamientos, hasLength(5));
          final enJornada = j.emparejamientos.expand((e) => [e.local, e.visitante]).toSet();
          expect(enJornada, hasLength(10), reason: 'nadie juega dos veces la misma jornada');
          for (final e in j.emparejamientos) {
            parejas.add(([e.local, e.visitante]..sort()).join('-'));
          }
        }
        expect(parejas, hasLength(45), reason: 'vuelta ${vuelta + 1}');
      }
    });

    test('la misma semilla da siempre el mismo calendario y cada vuelta cambia', () {
      final a = Calendario(amigos, 7), b = Calendario(amigos, 7);
      expect(a.jornada(5).emparejamientos.toString(), b.jornada(5).emparejamientos.toString());
      final vuelta1 = [for (var n = 1; n <= 9; n++) a.jornada(n).emparejamientos.toString()];
      final vuelta2 = [for (var n = 10; n <= 18; n++) a.jornada(n).emparejamientos.toString()];
      expect(vuelta1, isNot(equals(vuelta2)));
    });

    test('con número impar descansa uno cada jornada', () {
      final cal = Calendario(amigos.take(5).toList(), 3);
      final descansos = {for (var n = 1; n <= 5; n++) cal.jornada(n).descansa};
      expect(descansos, hasLength(5));
      expect(cal.jornada(1).emparejamientos, hasLength(2));
    });
  });

  group('Enfrentamientos, clasificación y presupuesto', () {
    final pedro = _once(4, 3, 3, equipoId: 1);
    final jose = _once(4, 4, 2, equipoId: 2);

    PuntosJornada puntos({required EstadoPartidoReal equipo2, int puntosPedro = 5, int puntosJose = 3}) =>
        PuntosJornada(
          estadoPorEquipo: {1: EstadoPartidoReal.terminado, 2: equipo2},
          puntosPorJugador: {
            for (final j in pedro) j.id: DesglosePuntos([Concepto('x', puntosPedro)]),
            for (final j in jose.skip(1)) j.id: DesglosePuntos([Concepto('x', puntosJose)]),
            // El portero de Jose no jugó: no tiene puntos -> 0
          },
        );

    test('gana quien suma más puntos fantasy', () {
      final r = resolverEnfrentamiento(const Emparejamiento('Pedro', 'Jose'),
          {'Pedro': pedro, 'Jose': jose}, puntos(equipo2: EstadoPartidoReal.terminado));
      expect(r.pendiente, isFalse);
      expect(r.puntosLocal, 55);
      expect(r.puntosVisitante, 30);
      expect(r.ganador, 'Pedro');
    });

    test('si un partido se aplaza, el enfrentamiento queda pendiente', () {
      final r = resolverEnfrentamiento(const Emparejamiento('Pedro', 'Jose'),
          {'Pedro': pedro, 'Jose': jose}, puntos(equipo2: EstadoPartidoReal.aplazado));
      expect(r.pendiente, isTrue);
      expect(r.ganador, isNull);
      final tabla = clasificacion(['Pedro', 'Jose'], [r]);
      expect(tabla.every((f) => f.jugados == 0), isTrue);
    });

    test('3 puntos por ganar, 1 por empatar y 5 M por punto', () {
      const pj = Emparejamiento('Pedro', 'Jose');
      final resultados = [
        ResultadoEnfrentamiento(emparejamiento: pj, puntosLocal: 50, puntosVisitante: 40, pendiente: false),
        ResultadoEnfrentamiento(emparejamiento: pj, puntosLocal: 30, puntosVisitante: 30, pendiente: false),
        ResultadoEnfrentamiento(emparejamiento: pj, puntosLocal: 20, puntosVisitante: 45, pendiente: false),
      ];
      final tabla = clasificacion(['Pedro', 'Jose'], resultados);
      final p = tabla.firstWhere((f) => f.participante == 'Pedro');
      final j = tabla.firstWhere((f) => f.participante == 'Jose');
      expect((p.ganados, p.empatados, p.perdidos, p.puntos), (1, 1, 1, 4));
      expect(j.puntos, 4);
      // Empatados a puntos: desempata los puntos fantasy (Jose 115 > Pedro 100)
      expect(tabla.first.participante, 'Jose');
      expect(presupuestoDe(p), 220);
      expect(presupuestoDe(p, const ConfigLiga(millonesPorPuntoLiga: 1)), 204);
    });
  });

  test('lee el ejemplo con formato de API-Football', () {
    final datos = jsonDecode(File('ejemplos/jornada_ejemplo.json').readAsStringSync());
    final entrada = (datos['partidos'] as List).first;
    final partido = PartidoApi.desdeJson(entrada['fixture']);
    expect(partido.estado, EstadoPartidoReal.terminado);
    final actuaciones = actuacionesDesdeApi(partido, entrada['players'], entrada['events']);
    final medio = actuaciones.firstWhere((a) => a.nombre == 'Medio Creativo');
    expect(medio.posicion, Posicion.medio);
    expect(medio.estadisticas.goles, 1);
    expect(medio.estadisticas.golesEncajadosEquipo, 1);
    expect(const ReglasPuntuacion().calcular(medio.posicion!, medio.estadisticas).total, 13);
    final aplazado = PartidoApi.desdeJson((datos['partidos'] as List)[1]['fixture']);
    expect(aplazado.estado, EstadoPartidoReal.aplazado);
  });

  group('Álbum', () {
    const reglas = ReglasAlbum();
    final equipos = {
      1: [for (var i = 1; i <= 25; i++) i], // equipo con 25 jugadores
      2: [for (var i = 101; i <= 110; i++) i], // equipo con solo 10
    };

    test('15 cromos completan un equipo y dan 10 M', () {
      final e = reglas.estado({for (var i = 1; i <= 15; i++) i}, equipos);
      expect(e.conseguidosPorEquipo[1], 15);
      expect(e.equiposCompletos, {1});
      expect(e.millonesExtra, 10);
    });

    test('con 14 todavía no', () {
      expect(reglas.estado({for (var i = 1; i <= 14; i++) i}, equipos).millonesExtra, 0);
    });

    test('si el equipo tiene menos de 15, hay que tenerlos todos', () {
      expect(reglas.estado({for (var i = 101; i <= 109; i++) i}, equipos).equiposCompletos, isEmpty);
      expect(reglas.estado({for (var i = 101; i <= 110; i++) i}, equipos).equiposCompletos, {2});
    });

    test('completar todos los equipos da 50 M más', () {
      final todos = {for (final l in equipos.values) ...l};
      final e = reglas.estado(todos, equipos);
      expect(e.albumCompleto, isTrue);
      expect(e.millonesExtra, 10 + 10 + 50);
    });

    test('el álbum se suma al presupuesto', () {
      final fila = FilaClasificacion('Pedro')..puntos = 6;
      expect(presupuestoDe(fila, const ConfigLiga(), 20), 200 + 30 + 20);
    });
  });
}
