import 'dart:convert';
import 'dart:math';

import 'datos_liga.dart';
import 'estadisticas.dart';
import 'jugador.dart';
import 'liga.dart';
import 'posicion.dart';
import 'puntuacion.dart';

/// Datos de LaLiga desde la API pública (no oficial) de ESPN. No necesita
/// clave. Como no es oficial, el formato podría cambiar sin avisar.
const baseEspn = 'https://site.api.espn.com/apis/site/v2/sports/soccer/esp.1';

/// Función que descarga una URL y devuelve el texto (la pone la app o el
/// programa de línea de comandos, para que el motor no dependa de dart:io).
typedef Descargar = Future<String> Function(Uri uri);

int _int(dynamic v) => v is int ? v : (v is num ? v.round() : int.tryParse('$v') ?? 0);

// ---------------------------------------------------------------------------
// Equipos, plantillas y partidos

List<EquipoLiga> equiposDeEspn(Map<String, dynamic> json) => [
      for (final t in json['sports'][0]['leagues'][0]['teams'] as List)
        EquipoLiga(
          id: _int(t['team']['id']),
          nombre: t['team']['displayName'] as String,
          siglas: t['team']['abbreviation'] as String,
          color: t['team']['color'] as String?,
          color2: t['team']['alternateColor'] as String?,
        ),
    ];

/// Los equipos de la temporada, sacados de los partidos del calendario.
/// (La lista /teams de ESPN no deja leerse desde el navegador, el calendario sí).
List<EquipoLiga> equiposDeEventos(Iterable<Map<String, dynamic>> eventos) {
  final equipos = <int, EquipoLiga>{};
  for (final e in eventos) {
    for (final c in ((e['competitions'] as List).first as Map<String, dynamic>)['competitors'] as List) {
      final t = c['team'] as Map<String, dynamic>;
      final id = _int(t['id']);
      equipos[id] ??= EquipoLiga(
        id: id,
        nombre: t['displayName'] as String,
        siglas: t['abbreviation'] as String,
        color: t['color'] as String?,
        color2: t['alternateColor'] as String?,
      );
    }
  }
  return equipos.values.toList()..sort((a, b) => a.nombre.compareTo(b.nombre));
}

/// Jugadores de la plantilla (sin precio todavía).
List<Jugador> plantillaDeEspn(Map<String, dynamic> json, EquipoLiga equipo) => [
      for (final a in json['athletes'] as List)
        if (Posicion.desdeApi(a['position']?['abbreviation'] as String?) case final pos?)
          Jugador(
            id: _int(a['id']),
            nombre: (a['displayName'] ?? a['fullName']) as String,
            equipoId: equipo.id,
            equipo: equipo.nombre,
            posicion: pos,
            precio: 0,
            dorsal: int.tryParse('${a['jersey']}'),
          ),
    ];

EstadoPartidoReal _estado(Map<String, dynamic> status) {
  final tipo = status['type'] as Map<String, dynamic>;
  final nombre = tipo['name'] as String? ?? '';
  if (nombre.contains('POSTPONED') ||
      nombre.contains('CANCELED') ||
      nombre.contains('ABANDONED') ||
      nombre.contains('SUSPENDED')) {
    return EstadoPartidoReal.aplazado;
  }
  if (tipo['completed'] == true) return EstadoPartidoReal.terminado;
  if (tipo['state'] == 'pre') return EstadoPartidoReal.porJugar;
  return EstadoPartidoReal.enJuego;
}

PartidoLiga partidoDeEspn(Map<String, dynamic> evento) {
  final c = (evento['competitions'] as List).first as Map<String, dynamic>;
  final equipos = c['competitors'] as List;
  Map<String, dynamic> lado(String l) => equipos.firstWhere((x) => x['homeAway'] == l) as Map<String, dynamic>;
  final estado = _estado((evento['status'] ?? c['status']) as Map<String, dynamic>);
  final conMarcador = estado == EstadoPartidoReal.terminado || estado == EstadoPartidoReal.enJuego;
  return PartidoLiga(
    id: _int(evento['id']),
    fecha: DateTime.parse(evento['date'] as String),
    localId: _int(lado('home')['team']['id']),
    visitanteId: _int(lado('away')['team']['id']),
    estado: estado,
    golesLocal: conMarcador ? _int(lado('home')['score']) : null,
    golesVisitante: conMarcador ? _int(lado('away')['score']) : null,
    minuto: estado == EstadoPartidoReal.enJuego
        ? max(1, (((evento['status'] ?? c['status'])['clock'] as num? ?? 0) / 60).ceil())
        : null,
  );
}

/// Agrupa los 380 partidos en 38 jornadas. ESPN no dice el número de
/// jornada, pero numera los partidos de 10 en 10 por jornada: se usan esos
/// bloques (así un partido aplazado sigue en su jornada aunque cambie de
/// fecha) y se ordenan por fecha. Si no cuadra, se agrupa por fechas.
List<List<PartidoLiga>> agruparEnJornadas(List<PartidoLiga> partidos, {int equiposEnLiga = 20}) {
  final porJornada = equiposEnLiga ~/ 2;
  final ordenados = [...partidos]..sort((a, b) => a.id.compareTo(b.id));
  final bloques = <List<PartidoLiga>>[];
  var valido = ordenados.length % porJornada == 0;
  for (var i = 0; valido && i < ordenados.length; i += porJornada) {
    final b = ordenados.sublist(i, i + porJornada);
    final equipos = {for (final p in b) ...[p.localId, p.visitanteId]};
    if (equipos.length != equiposEnLiga) valido = false;
    bloques.add(b);
  }
  if (!valido) {
    // Plan B: por fecha, empezando jornada nueva cuando un equipo se repite.
    bloques.clear();
    final porFecha = [...partidos]..sort((a, b) => a.fecha.compareTo(b.fecha));
    var actual = <PartidoLiga>[];
    final vistos = <int>{};
    for (final p in porFecha) {
      if (vistos.contains(p.localId) || vistos.contains(p.visitanteId)) {
        bloques.add(actual);
        actual = [];
        vistos.clear();
      }
      actual.add(p);
      vistos.addAll([p.localId, p.visitanteId]);
    }
    if (actual.isNotEmpty) bloques.add(actual);
  }
  DateTime mediana(List<PartidoLiga> b) => (b.map((p) => p.fecha).toList()..sort())[b.length ~/ 2];
  bloques.sort((a, b) => mediana(a).compareTo(mediana(b)));
  for (final b in bloques) {
    b.sort((x, y) => x.fecha.compareTo(y.fecha));
  }
  return bloques;
}

// ---------------------------------------------------------------------------
// Estadísticas de un partido

/// Posición a partir de lo que pone ESPN en la alineación ("CD-L", "AM"…).
Posicion? posicionDeAlineacion(String? abreviatura) {
  final a = (abreviatura ?? '').toUpperCase();
  if (a.isEmpty || a == 'SUB') return null;
  if (a == 'G' || a == 'GK') return Posicion.portero;
  if (a.startsWith('CD') || a == 'D' || a == 'LB' || a == 'RB' || a.startsWith('CB') || a.endsWith('WB')) {
    return Posicion.defensa;
  }
  if (a == 'F' || a.startsWith('CF') || a == 'ST' || a == 'LW' || a == 'RW' || a == 'LF' || a == 'RF') {
    return Posicion.delantero;
  }
  return Posicion.medio;
}

/// Nota del partido calculada por el juego (de 3 a 10), a partir de las
/// estadísticas, porque la fuente gratuita no da notas.
double notaPropia({
  required Posicion posicion,
  required int minutos,
  int goles = 0,
  int asistencias = 0,
  int tiros = 0,
  int tirosAPuerta = 0,
  int paradas = 0,
  int encajados = 0,
  int amarillas = 0,
  int rojas = 0,
  int golesEnPropia = 0,
  int penaltisFallados = 0,
  int penaltisParados = 0,
  int faltasCometidas = 0,
  int faltasRecibidas = 0,
  int fuerasDeJuego = 0,
  int resultado = 0, // 1 gana, 0 empata, -1 pierde
}) {
  final atras = posicion == Posicion.portero || posicion == Posicion.defensa;
  var n = 6.0;
  n += goles * (atras ? 1.2 : posicion == Posicion.medio ? 1.0 : 0.9);
  n += asistencias * 0.7;
  n += tirosAPuerta * 0.15 - max(0, tiros - tirosAPuerta) * 0.03;
  if (posicion == Posicion.portero) n += paradas * 0.25;
  if (minutos >= 60) {
    if (atras) n += encajados == 0 ? 0.6 : -min(1.2, encajados * 0.3);
    if (posicion == Posicion.medio && encajados == 0) n += 0.2;
  }
  n -= amarillas * 0.3 + rojas * 1.5 + golesEnPropia * 1.0 + penaltisFallados * 0.8;
  n += penaltisParados * 1.0;
  n += faltasRecibidas * 0.05 - faltasCometidas * 0.05 - fuerasDeJuego * 0.05;
  n += resultado * 0.3;
  if (minutos < 30) n = 6 + (n - 6) * max(minutos, 10) / 30;
  return (n.clamp(3.0, 10.0) * 10).round() / 10;
}

/// Estadísticas de cada jugador que jugó, sacadas del resumen del partido
/// (/summary?event=ID). [posiciones] son las de la plantilla.
List<EstadisticasPartido> estadisticasDeResumen(
  Map<String, dynamic> resumen,
  PartidoLiga partido,
  Map<int, Posicion> posiciones, {
  int? minutoActual,
}) {
  // Si el partido está en juego, los que siguen en el campo llevan hasta ahora.
  final fin = minutoActual == null ? 90 : min(90, max(1, minutoActual));
  int minuto(Map<String, dynamic> evento) =>
      min(90, max(1, ((evento['clock']?['value'] as num? ?? 0) / 60).round()));
  List<int> participantes(Map<String, dynamic> e) => [
        for (final p in e['participants'] as List? ?? const []) _int(p['athlete']['id']),
      ];

  final entra = <int, int>{}, sale = <int, int>{}, expulsado = <int, int>{};
  final fallados = <int, int>{};
  final paradosContra = <(int, int)>[]; // (minuto, equipo que tiraba)
  for (final e in (resumen['keyEvents'] as List? ?? const []).cast<Map<String, dynamic>>()) {
    final tipo = e['type']?['type'] as String? ?? '';
    final ps = participantes(e);
    if (tipo == 'substitution' && ps.length >= 2) {
      entra[ps[0]] = minuto(e);
      sale[ps[1]] = minuto(e);
    } else if (tipo == 'red-card' && ps.isNotEmpty) {
      expulsado[ps[0]] = minuto(e);
    } else if ((tipo == 'penalty---missed' || tipo == 'penalty---saved') && ps.isNotEmpty) {
      fallados[ps[0]] = (fallados[ps[0]] ?? 0) + 1;
      if (tipo == 'penalty---saved') paradosContra.add((minuto(e), _int(e['team']?['id'])));
    }
  }

  final resultado = <EstadisticasPartido>[];
  final porteros = <int, List<(int, int, int)>>{}; // equipo -> (jugador, desde, hasta)
  final filas = <(int, int, Posicion, Map<String, num>, int)>[]; // equipo, id, pos, stats, minutos

  for (final bloque in (resumen['rosters'] as List? ?? const []).cast<Map<String, dynamic>>()) {
    final equipoId = _int(bloque['team']['id']);
    for (final p in (bloque['roster'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final id = _int(p['athlete']['id']);
      final titular = p['starter'] == true;
      final suplenteQueEntra = p['subbedIn'] == true;
      if (!titular && !suplenteQueEntra) continue;
      final desde = titular ? 0 : (entra[id] ?? 60);
      final hasta = sale[id] ?? expulsado[id] ?? fin;
      final minutos = max(1, hasta - desde);
      final stats = {
        for (final s in (p['stats'] as List? ?? const []).cast<Map<String, dynamic>>())
          s['name'] as String: (s['value'] as num? ?? 0),
      };
      final pos = posiciones[id] ?? posicionDeAlineacion(p['position']?['abbreviation'] as String?) ?? Posicion.medio;
      if (pos == Posicion.portero) (porteros[equipoId] ??= []).add((id, desde, hasta));
      filas.add((equipoId, id, pos, stats, minutos));
    }
  }

  final parados = <int, int>{};
  for (final (minutoPenalti, equipoTirador) in paradosContra) {
    final rival = partido.localId == equipoTirador ? partido.visitanteId : partido.localId;
    final enCampo = (porteros[rival] ?? const []).where((g) => g.$2 <= minutoPenalti && minutoPenalti <= g.$3);
    final portero = enCampo.isNotEmpty ? enCampo.first.$1 : (porteros[rival]?.first.$1);
    if (portero != null) parados[portero] = (parados[portero] ?? 0) + 1;
  }

  for (final (equipoId, id, pos, s, minutos) in filas) {
    int v(String nombre) => (s[nombre] ?? 0).round();
    final encajados = partido.golesEncajadosPor(equipoId);
    final aFavor = equipoId == partido.localId ? partido.golesLocal ?? 0 : partido.golesVisitante ?? 0;
    final rojas = v('redCards') > 0 || expulsado.containsKey(id) ? 1 : 0;
    final e = EstadisticasPartido(
      jugadorId: id,
      minutos: minutos,
      goles: v('totalGoals'),
      asistencias: v('goalAssists'),
      golesEncajadosEquipo: encajados,
      paradas: v('saves'),
      penaltisParados: parados[id] ?? 0,
      penaltisFallados: fallados[id] ?? 0,
      golesEnPropia: v('ownGoals'),
      amarillas: min(1, v('yellowCards')),
      rojas: rojas,
      nota: notaPropia(
        posicion: pos,
        minutos: minutos,
        goles: v('totalGoals'),
        asistencias: v('goalAssists'),
        tiros: v('totalShots'),
        tirosAPuerta: v('shotsOnTarget'),
        paradas: v('saves'),
        encajados: encajados,
        amarillas: min(1, v('yellowCards')),
        rojas: rojas,
        golesEnPropia: v('ownGoals'),
        penaltisFallados: fallados[id] ?? 0,
        penaltisParados: parados[id] ?? 0,
        faltasCometidas: v('foulsCommitted'),
        faltasRecibidas: v('foulsSuffered'),
        fuerasDeJuego: v('offsides'),
        resultado: aFavor.compareTo(encajados),
      ),
    );
    resultado.add(e);
  }
  return resultado;
}

// ---------------------------------------------------------------------------
// Precios

/// Fuerza de cada equipo entre 0 (el peor) y 1 (el mejor), según sus puntos
/// por partido en la Liga (3 por victoria, 1 por empate).
Map<int, double> fuerzaEquipos(Iterable<PartidoLiga> partidos) {
  final puntos = <int, int>{}, jugados = <int, int>{};
  for (final p in partidos) {
    final l = p.golesLocal, v = p.golesVisitante;
    if (p.estado != EstadoPartidoReal.terminado || l == null || v == null) continue;
    for (final (id, a, b) in [(p.localId, l, v), (p.visitanteId, v, l)]) {
      jugados[id] = (jugados[id] ?? 0) + 1;
      puntos[id] = (puntos[id] ?? 0) + (a > b ? 3 : a == b ? 1 : 0);
    }
  }
  final media = {for (final e in jugados.entries) e.key: puntos[e.key]! / e.value};
  if (media.isEmpty) return {};
  final peor = media.values.reduce(min), mejor = media.values.reduce(max);
  return {
    for (final e in media.entries) e.key: mejor == peor ? 0.5 : (e.value - peor) / (mejor - peor),
  };
}

/// Precio (en millones) según los puntos de la temporada y lo bueno que es
/// su equipo: valor = puntos × (0,3 + 1,4 × fuerza del equipo). Así, con los
/// mismos puntos, uno del líder vale unas 5-6 veces más que uno del último.
/// El de más valor cuesta [maximo] y el que no ha jugado, [minimo]; la curva
/// ([exponente] > 1) deja pocos jugadores caros y muchos baratos.
Map<int, int> calcularPrecios(
  List<Jugador> jugadores,
  Map<int, List<EstadisticasPartido>> estadisticas, {
  Map<int, double> fuerza = const {},
  ReglasPuntuacion reglas = const ReglasPuntuacion(),
  int minimo = 3,
  int maximo = 100,
  double base = 0.3,
  double rango = 1.4,
  double exponente = 1.15,
}) {
  final porId = {for (final j in jugadores) j.id: j};
  final total = <int, int>{};
  for (final partido in estadisticas.values) {
    for (final s in partido) {
      final j = porId[s.jugadorId];
      if (j != null) total[j.id] = (total[j.id] ?? 0) + reglas.calcular(j.posicion, s).total;
    }
  }
  final valor = {
    for (final j in jugadores) j.id: max(0, total[j.id] ?? 0) * (base + rango * (fuerza[j.equipoId] ?? 0.5)),
  };
  final mejor = valor.values.fold(0.0, max);
  return {
    for (final j in jugadores)
      j.id: mejor == 0 ? minimo : (minimo + (maximo - minimo) * pow(valor[j.id]! / mejor, exponente)).round(),
  };
}

// ---------------------------------------------------------------------------
// Descargar todo

/// Descarga (o pone al día) los datos de la temporada actual.
/// Con [anterior], solo descarga los partidos terminados nuevos y mantiene
/// los precios que ya había (los precios son fijos), salvo con
/// [recalcularPrecios].
///
/// Con [ligero] (para actualizar cada pocos minutos en día de partido) no
/// vuelve a bajar equipos, plantillas ni el calendario entero si las
/// plantillas tienen menos de un día: solo los días con partidos recientes o
/// en juego. Los partidos en juego se guardan como provisionales ([DatosLiga.enVivo]).
Future<DatosLiga> actualizarDesdeEspn(
  Descargar descargar, {
  DatosLiga? anterior,
  bool recalcularPrecios = false,
  bool ligero = false,
  DateTime? ahora,
  void Function(String)? progreso,
}) async {
  final momento = (ahora ?? DateTime.now()).toUtc();
  Future<Map<String, dynamic>> pedir(String ruta, [Map<String, String>? q]) async {
    final uri = Uri.parse('$baseEspn$ruta').replace(queryParameters: q);
    final json = jsonDecode(await descargar(uri)) as Map<String, dynamic>;
    if (json['code'] != null && json['events'] == null && json['sports'] == null && json['athletes'] == null &&
        json['rosters'] == null) {
      throw StateError('ESPN respondió ${json['code']}: ${json['message']} ($uri)');
    }
    return json;
  }

  final rapido = ligero &&
      anterior != null &&
      !recalcularPrecios &&
      momento.difference(anterior.plantillas).inHours < 24;

  late List<EquipoLiga> equipos;
  late List<List<PartidoLiga>> jornadas;
  late List<Jugador> jugadores;
  late String temporadaTexto;

  if (rapido) {
    equipos = anterior.equipos;
    jugadores = anterior.jugadores;
    temporadaTexto = anterior.temporada;
    // Partidos que interesan: los que ya deberían haber empezado y no tienen
    // estadísticas definitivas (de la última semana).
    final pendientes = [
      for (final j in anterior.jornadas)
        for (final p in j)
          if (!anterior.estadisticas.containsKey(p.id) &&
              p.estado != EstadoPartidoReal.aplazado &&
              p.fecha.isBefore(momento.add(const Duration(minutes: 15))) &&
              p.fecha.isAfter(momento.subtract(const Duration(days: 7))))
            p,
    ];
    String dia(DateTime d) =>
        '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
    // ESPN agrupa los días con su hora (EE. UU.): se pide también el día anterior.
    final dias = <String>{
      for (final p in pendientes) ...[dia(p.fecha.toUtc()), dia(p.fecha.toUtc().subtract(const Duration(days: 1)))],
    };
    final nuevos = <int, PartidoLiga>{};
    for (final (i, d) in dias.indexed) {
      progreso?.call('Resultados ${i + 1}/${dias.length}');
      final r = await pedir('/scoreboard', {'dates': d});
      for (final e in (r['events'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        final p = partidoDeEspn(e);
        nuevos[p.id] = p;
      }
    }
    jornadas = [
      for (final j in anterior.jornadas) [for (final p in j) nuevos[p.id] ?? p],
    ];
  } else {
    progreso?.call('Calendario');
    final hoy = await pedir('/scoreboard');
    final temporada = hoy['season'] as Map<String, dynamic>;
    final tipo = temporada['type'];
    final anio = _int(temporada['year']);
    temporadaTexto = '$anio-${(anio + 1) % 100}';

    final eventos = <int, Map<String, dynamic>>{};
    for (final a in [anio, anio + 1]) {
      final r = await pedir('/scoreboard', {'dates': '$a', 'limit': '500'});
      for (final e in (r['events'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        if (e['season']?['type'] == tipo) eventos[_int(e['id'])] = e;
      }
    }
    equipos = equiposDeEventos(eventos.values);
    if (equipos.length < 2) throw StateError('ESPN no ha devuelto el calendario de la temporada');
    jornadas = agruparEnJornadas([for (final e in eventos.values) partidoDeEspn(e)], equiposEnLiga: equipos.length);

    jugadores = <Jugador>[];
    for (final (i, e) in equipos.indexed) {
      progreso?.call('Plantillas ${i + 1}/${equipos.length}');
      jugadores.addAll(plantillaDeEspn(await pedir('/teams/${e.id}/roster'), e));
    }
  }
  final posiciones = {for (final j in jugadores) j.id: j.posicion};

  final estadisticas = <int, List<EstadisticasPartido>>{...?anterior?.estadisticas};
  final enVivo = <int, List<EstadisticasPartido>>{};
  final aBajar = [
    for (final j in jornadas)
      for (final p in j)
        if ((p.estado == EstadoPartidoReal.terminado && !estadisticas.containsKey(p.id)) ||
            p.estado == EstadoPartidoReal.enJuego)
          p,
  ];
  for (final (i, p) in aBajar.indexed) {
    progreso?.call('Partidos ${i + 1}/${aBajar.length}');
    final resumen = await pedir('/summary', {'event': '${p.id}'});
    if (p.estado == EstadoPartidoReal.terminado) {
      estadisticas[p.id] = estadisticasDeResumen(resumen, p, posiciones);
    } else {
      enVivo[p.id] = estadisticasDeResumen(resumen, p, posiciones, minutoActual: p.minuto);
    }
  }

  final List<Jugador> conPrecio;
  if (rapido) {
    conPrecio = jugadores;
  } else {
    final calculados = calcularPrecios(jugadores, estadisticas, fuerza: fuerzaEquipos(jornadas.expand((j) => j)));
    final previos = {
      if (!recalcularPrecios)
        for (final j in anterior?.jugadores ?? const <Jugador>[]) j.id: j.precio,
    };
    conPrecio = [
      for (final j in jugadores)
        Jugador(
          id: j.id,
          nombre: j.nombre,
          equipoId: j.equipoId,
          equipo: j.equipo,
          posicion: j.posicion,
          precio: previos[j.id] ?? calculados[j.id]!,
          dorsal: j.dorsal,
        ),
    ];
  }

  return DatosLiga(
    temporada: temporadaTexto,
    generado: momento,
    equipos: equipos,
    jugadores: conPrecio,
    jornadas: jornadas,
    estadisticas: estadisticas,
    enVivo: enVivo,
    plantillas: rapido ? anterior.plantillas : momento,
  );
}
