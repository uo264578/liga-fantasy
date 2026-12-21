// Descarga de ESPN los datos de LaLiga de la temporada actual y los guarda
// en un JSON que usa la app (por defecto ../app/assets/laliga.json).
//
//   dart run bin/actualizar_laliga.dart [--recalcular-precios] [salida.json]
//
// Si el fichero ya existe, solo descarga los partidos nuevos y mantiene los
// precios (son fijos). Con --recalcular-precios los vuelve a calcular.
import 'dart:convert';
import 'dart:io';

import 'package:motor/motor.dart';

Future<void> main(List<String> argumentos) async {
  final recalcular = argumentos.contains('--recalcular-precios');
  final args = [for (final a in argumentos) if (!a.startsWith('--')) a];
  final salida = File(args.isNotEmpty ? args.first : '../app/assets/laliga.json');
  DatosLiga? anterior;
  if (salida.existsSync()) {
    anterior = DatosLiga.fromJson(jsonDecode(salida.readAsStringSync()) as Map<String, dynamic>);
    print('Datos anteriores: ${anterior.estadisticas.length} partidos ya descargados');
  }

  final cliente = HttpClient()..findProxy = HttpClient.findProxyFromEnvironment;
  var peticiones = 0;
  Future<String> descargar(Uri uri) async {
    for (var intento = 1;; intento++) {
      try {
        final req = await cliente.getUrl(uri);
        final res = await req.close();
        final cuerpo = await res.transform(utf8.decoder).join();
        peticiones++;
        if (res.statusCode == 200) return cuerpo;
        throw HttpException('HTTP ${res.statusCode}', uri: uri);
      } catch (e) {
        if (intento >= 3) rethrow;
        await Future<void>.delayed(Duration(seconds: 2 * intento));
      }
    }
  }

  String ultimo = '';
  final datos = await actualizarDesdeEspn(descargar, anterior: anterior, recalcularPrecios: recalcular, progreso: (t) {
    final etapa = t.split(' ').first;
    if (etapa != ultimo) stdout.writeln('… $t');
    ultimo = etapa;
  });
  cliente.close();

  salida
    ..createSync(recursive: true)
    ..writeAsStringSync(jsonEncode(datos.toJson()));
  final kb = (salida.lengthSync() / 1024).round();
  print('\nGuardado en ${salida.path} ($kb KB, $peticiones peticiones)');
  print('Temporada ${datos.temporada}: ${datos.equipos.length} equipos, ${datos.jugadores.length} jugadores, '
      '${datos.jornadas.length} jornadas, ${datos.estadisticas.length} partidos con estadísticas');
  final enCurso = datos.jornadaEnCurso;
  print('Jornada en curso: $enCurso (empieza ${datos.inicioJornada(enCurso).toLocal()})');

  final ultimaTerminada = enCurso - (datos.jornadaTerminada(enCurso) ? 0 : 1);
  if (ultimaTerminada >= 1) {
    final puntos = datos.puntosDeJornada(ultimaTerminada);
    final mejores = puntos.puntosPorJugador.entries.toList()
      ..sort((a, b) => b.value.total.compareTo(a.value.total));
    print('\nMejores de la jornada $ultimaTerminada:');
    for (final e in mejores.take(10)) {
      final j = datos.jugadorPorId[e.key]!;
      print('  ${e.value.total.toString().padLeft(3)}  ${j.posicion.abreviatura}  '
          '${j.nombre} (${j.equipo}, ${j.precio} M)  ${e.value.conceptos.join(', ')}');
    }
  }
  final caros = [...datos.jugadores]..sort((a, b) => b.precio.compareTo(a.precio));
  print('\nMás caros: ${caros.take(12).map((j) => '${j.nombre} ${j.precio}').join(', ')}');
}
