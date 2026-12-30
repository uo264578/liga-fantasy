import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'equipos.dart';
import 'jugadores.dart';

final _azar = Random();

/// Datos reales de la temporada que está usando la app.
late DatosLiga datosLiga;

// v2: precios nuevos (según puntos y fuerza del equipo).
const _clave = 'laliga_datos_v2';

void usarDatos(DatosLiga d) {
  datosLiga = d;
  equipos = [for (final e in d.equipos) equipoDe(e)]..sort((a, b) => a.nombre.compareTo(b.nombre));
  equipoPorId = {for (final e in equipos) e.id: e};
  catalogo = d.primeraPlantilla;
  puntosTemporada = d.puntosTemporada();
  jugadorPorId = d.jugadorPorId;
}

/// Carga los datos guardados en el móvil, o los que vienen con la app si
/// son más nuevos.
Future<void> cargarDatosLiga() async {
  final incluidos = DatosLiga.fromJson(
      jsonDecode(await rootBundle.loadString('assets/laliga.json')) as Map<String, dynamic>);
  DatosLiga? guardados;
  try {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clave);
    if (texto != null) guardados = DatosLiga.fromJson(jsonDecode(texto) as Map<String, dynamic>);
  } catch (_) {}
  usarDatos(guardados != null &&
          guardados.temporada == incluidos.temporada &&
          guardados.generado.isAfter(incluidos.generado)
      ? guardados
      : incluidos);
}

/// Descarga de ESPN lo nuevo (resultados y estadísticas de los partidos
/// terminados) y lo guarda en el móvil.
///
/// [ligero]: solo los partidos de hoy (para actualizar cada pocos minutos).
Future<void> actualizarDatosLiga({void Function(String)? progreso, bool ligero = false}) async {
  final cliente = http.Client();
  try {
    final nuevos = await actualizarDesdeEspn(
      (uri) async {
        // En la web, ESPN a veces devuelve copias guardadas que el navegador no
        // deja leer (sin cabecera CORS): un valor al azar pide una respuesta nueva.
        if (kIsWeb) uri = uri.replace(queryParameters: {...uri.queryParameters, '_': '${_azar.nextInt(1 << 30)}'});
        final r = await cliente.get(uri);
        if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode} en $uri');
        return utf8.decode(r.bodyBytes);
      },
      anterior: datosLiga.temporada.isEmpty ? null : datosLiga,
      ligero: ligero,
      progreso: progreso,
    );
    usarDatos(nuevos);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, jsonEncode(nuevos.toJson()));
  } finally {
    cliente.close();
  }
}

/// Hay algún partido de LaLiga en juego o a punto de empezar (para
/// actualizar a menudo).
bool hayPartidosEn(DateTime ahora) {
  for (final j in datosLiga.jornadas) {
    for (final p in j) {
      if (p.estado == EstadoPartidoReal.enJuego) return true;
      if (p.estado == EstadoPartidoReal.porJugar &&
          !datosLiga.estadisticas.containsKey(p.id) &&
          p.fecha.isBefore(ahora.add(const Duration(minutes: 5))) &&
          p.fecha.isAfter(ahora.subtract(const Duration(hours: 3)))) {
        return true;
      }
    }
  }
  return false;
}
