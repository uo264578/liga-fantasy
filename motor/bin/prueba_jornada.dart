// Prueba de datos: descarga una jornada de LaLiga de API-Football y calcula
// los puntos fantasy de cada jugador.
//
//   dart run bin/prueba_jornada.dart --ejemplo
//   APISPORTS_KEY=tu_clave dart run bin/prueba_jornada.dart --temporada 2024 --jornada 10
//
// Lo descargado se guarda en datos/ para no gastar peticiones si se repite.
import 'dart:convert';
import 'dart:io';

import 'package:motor/motor.dart';

const _host = 'v3.football.api-sports.io';

Future<void> main(List<String> args) async {
  String? valor(String nombre) {
    final i = args.indexOf(nombre);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  Map<String, dynamic> datos;
  if (args.contains('--ejemplo') || args.isEmpty) {
    print('Usando datos de EJEMPLO (inventados) de ejemplos/jornada_ejemplo.json\n');
    datos = _leer('ejemplos/jornada_ejemplo.json');
  } else {
    final temporada = int.tryParse(valor('--temporada') ?? '');
    final jornada = int.tryParse(valor('--jornada') ?? '');
    if (temporada == null || jornada == null) {
      stderr.writeln('Uso: --ejemplo  o  --temporada 2024 --jornada 10');
      exitCode = 64;
      return;
    }
    datos = await _descargar(temporada, jornada);
  }
  _mostrar(datos);
}

Map<String, dynamic> _leer(String ruta) =>
    jsonDecode(File(ruta).readAsStringSync()) as Map<String, dynamic>;

Future<Map<String, dynamic>> _descargar(int temporada, int jornada) async {
  final cache = File('datos/temporada_${temporada}_jornada_$jornada.json');
  if (cache.existsSync()) {
    print('Usando lo ya descargado en ${cache.path}\n');
    return _leer(cache.path);
  }
  final clave = Platform.environment['APISPORTS_KEY'] ?? '';
  final cliente = HttpClient()..findProxy = HttpClient.findProxyFromEnvironment;
  var peticiones = 0;

  Future<Map<String, dynamic>> pedir(String ruta, Map<String, String> parametros) async {
    final uri = Uri.https(_host, ruta, parametros);
    final req = await cliente.getUrl(uri);
    req.headers.set('x-apisports-key', clave);
    final res = await req.close();
    final cuerpo = await res.transform(utf8.decoder).join();
    peticiones++;
    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode} en $uri: $cuerpo');
    }
    final json = jsonDecode(cuerpo) as Map<String, dynamic>;
    final errores = json['errors'];
    if (errores is Map && errores.isNotEmpty || errores is List && errores.isNotEmpty) {
      throw HttpException('La API devolvió errores en $uri: $errores');
    }
    return json;
  }

  try {
    final fixtures = await pedir('/fixtures', {
      'league': '$idLaLiga',
      'season': '$temporada',
      'round': 'Regular Season - $jornada',
    });
    final partidos = <Map<String, dynamic>>[];
    for (final f in fixtures['response'] as List) {
      final partido = PartidoApi.desdeJson(f as Map<String, dynamic>);
      final entrada = <String, dynamic>{'fixture': f};
      if (partido.estado == EstadoPartidoReal.terminado) {
        entrada['players'] = await pedir('/fixtures/players', {'fixture': '${partido.id}'});
        entrada['events'] = await pedir('/fixtures/events', {'fixture': '${partido.id}'});
      }
      partidos.add(entrada);
    }
    final datos = {'temporada': temporada, 'jornada': jornada, 'partidos': partidos};
    cache
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(datos));
    print('Descargado con $peticiones peticiones y guardado en ${cache.path}\n');
    return datos;
  } finally {
    cliente.close();
  }
}

void _mostrar(Map<String, dynamic> datos) {
  const reglas = ReglasPuntuacion();
  final todos = <(ActuacionApi, DesglosePuntos)>[];

  for (final entrada in datos['partidos'] as List) {
    final partido = PartidoApi.desdeJson(entrada['fixture'] as Map<String, dynamic>);
    print('=== $partido');
    if (partido.estado != EstadoPartidoReal.terminado) {
      print('    Sin terminar (${partido.estado.name}): sus jugadores quedan pendientes.\n');
      continue;
    }
    final actuaciones = actuacionesDesdeApi(
      partido,
      entrada['players'] as Map<String, dynamic>,
      entrada['events'] as Map<String, dynamic>?,
    );
    final conPuntos = [
      for (final a in actuaciones)
        if (a.posicion != null && a.estadisticas.minutos > 0)
          (a, reglas.calcular(a.posicion!, a.estadisticas)),
    ]..sort((x, y) => y.$2.total.compareTo(x.$2.total));
    todos.addAll(conPuntos);
    for (final (a, p) in conPuntos) {
      print('  ${p.total.toString().padLeft(3)}  ${a.posicion!.abreviatura}  '
          '${a.nombre.padRight(24)} ${a.equipo.padRight(20)} ${p.conceptos.join(', ')}');
    }
    print('');
  }

  todos.sort((x, y) => y.$2.total.compareTo(x.$2.total));
  print('=== Mejores de la jornada');
  for (final (a, p) in todos.take(15)) {
    print('  ${p.total.toString().padLeft(3)}  ${a.posicion!.abreviatura}  ${a.nombre} (${a.equipo})');
  }
}
