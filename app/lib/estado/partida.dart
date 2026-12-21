import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../datos/jugadores.dart';
import '../datos/laliga.dart';
import 'bots.dart';

/// Estado de la liga (todo en el móvil, sin servidor todavía). Los puntos
/// salen de los partidos reales de LaLiga.
class Partida extends ChangeNotifier {
  static const yo = 'Tú';
  static const amigos = [yo, 'Jose', 'Ana', 'Luis', 'Marta', 'Sara', 'Dani', 'Lucía', 'Iker', 'Nora'];
  static const _clave = 'liga_real_v1';
  static const config = ConfigLiga();
  static const reglasAlbum = ReglasAlbum();
  static const reglas = ReglasPuntuacion();

  static Map<int, List<int>> get jugadoresPorEquipo {
    final m = <int, List<int>>{};
    for (final j in catalogo) {
      (m[j.equipoId] ??= []).add(j.id);
    }
    return m;
  }

  /// false hasta que se elige cómo empezar la liga.
  bool empezada = false;

  /// Jornada de LaLiga en la que empieza nuestra liga.
  int inicio = 1;

  /// true: se juega en directo (las alineaciones se cierran solas al empezar
  /// la jornada real). false: repetición de jornadas ya jugadas.
  bool directo = false;

  int semilla = Random().nextInt(1 << 30);

  /// Jornada de nuestra liga (empieza en 1).
  int jornada = 1;
  Formacion formacion = formacionesValidas.firstWhere((f) => f.nombre == '4-3-3');
  Map<Posicion, List<Jugador?>> huecos = {};

  /// Tu 11 guardado. Se puede cambiar y volver a guardar hasta que empiece
  /// la jornada; entonces se usa este (y sigue guardado para la siguiente).
  List<int>? guardada;

  /// Alineaciones de cada jornada ya empezada: jornada -> participante -> ids.
  Map<int, Map<String, List<int>>> cerradas = {};

  /// Cromos desbloqueados de cada participante.
  Map<String, Set<int>> album = {};
  List<int> nuevosCromos = [];
  Set<int> equiposCompletadosAhora = {};
  bool albumCompletadoAhora = false;

  SharedPreferences? _prefs;

  Partida() {
    _ajustarHuecos();
  }

  // ---- Jornadas -------------------------------------------------------------

  int get jornadasLaLiga => datosLiga.jornadas.length;
  int laLigaDe(int j) => inicio + j - 1;
  int get jornadaLaLiga => laLigaDe(jornada);
  bool get finTemporada => jornadaLaLiga > jornadasLaLiga;

  /// Jornada de LaLiga que se está jugando ahora mismo en la vida real.
  int get jornadaRealEnCurso => datosLiga.jornadaEnCurso;

  Calendario get calendario => Calendario(amigos, semilla);
  JornadaFantasy get jornadaActual => calendario.jornada(jornada);
  Emparejamiento get miEnfrentamiento => jornadaActual.emparejamientos.firstWhere((e) => e.incluye(yo));
  String get rival => miEnfrentamiento.rivalDe(yo)!;

  bool get cerrada => cerradas.containsKey(jornada);

  /// Cuándo se cierran las alineaciones (al empezar el primer partido real).
  DateTime? get cierre => finTemporada ? null : datosLiga.inicioJornada(jornadaLaLiga);

  /// Se puede pasar a la siguiente cuando la jornada real ha terminado
  /// (los aplazados quedan pendientes y se suman cuando se jueguen).
  bool get puedeAvanzar => cerrada && !finTemporada && datosLiga.jornadaTerminada(jornadaLaLiga);

  // Cachés: se vacían en cada cambio (ver notifyListeners).
  final Map<int, PuntosJornada> _puntos = {};
  List<FilaClasificacion>? _tabla;

  Object? _claveTemporada;

  @override
  void notifyListeners() {
    _puntos.clear();
    _tabla = null;
    _actualizarPuntosTemporada();
    super.notifyListeners();
  }

  /// Los puntos de temporada de las cartas cuentan solo hasta la jornada que
  /// estamos jugando (en la repetición no se ve el futuro).
  void _actualizarPuntosTemporada() {
    final antesDe = (!empezada || finTemporada) ? null : datosLiga.inicioJornada(jornadaLaLiga);
    final clave = (datosLiga, antesDe);
    if (clave == _claveTemporada) return;
    _claveTemporada = clave;
    puntosTemporada = datosLiga.puntosTemporada(antesDe: antesDe, reglas: reglas);
  }

  PuntosJornada puntosDe(int j) => _puntos[j] ??= datosLiga.puntosDeJornada(laLigaDe(j), reglas);
  PuntosJornada get puntosActuales => puntosDe(jornada);

  /// Puntos de un jugador en la jornada actual (null si su partido no ha terminado).
  int? puntosJugador(Jugador j) => cerrada ? puntosActuales.puntosDe(j) : null;
  DesglosePuntos? desgloseJugador(Jugador j) => puntosActuales.puntosPorJugador[j.id];

  /// Lo mismo para cualquier jornada ya empezada (para el historial).
  int? puntosJugadorEn(int n, Jugador j) => cerradas.containsKey(n) ? puntosDe(n).puntosDe(j) : null;
  DesglosePuntos? desgloseEn(int n, Jugador j) => puntosDe(n).puntosPorJugador[j.id];

  /// Jornadas ya empezadas, de la más reciente a la más antigua.
  List<int> get jornadasJugadas => cerradas.keys.toList()..sort((a, b) => b.compareTo(a));

  List<Jugador> _ids(List<int> ids) => [for (final id in ids) ?jugadorPorId[id]];

  List<Jugador> get miAlineacion => [
        for (final p in Posicion.values) ...?huecos[p]?.whereType<Jugador>(),
      ];

  List<Jugador> alineacionDe(String participante, [int? j]) {
    final n = j ?? jornada;
    if (participante == yo && n == jornada && !cerrada) return miAlineacion;
    return _ids(cerradas[n]?[participante] ?? const []);
  }

  /// Resultados de una jornada (calculados con los datos reales).
  List<ResultadoEnfrentamiento> resultadosDe(int j) {
    final lineas = cerradas[j];
    if (lineas == null) return const [];
    final puntos = puntosDe(j);
    final alineaciones = {for (final e in lineas.entries) e.key: _ids(e.value)};
    return [
      for (final e in calendario.jornada(j).emparejamientos) resolverEnfrentamiento(e, alineaciones, puntos),
    ];
  }

  ResultadoEnfrentamiento? get miResultado =>
      resultadosDe(jornada).where((r) => r.emparejamiento.incluye(yo)).firstOrNull;

  List<ResultadoEnfrentamiento> get todosLosResultados => [
        for (final j in cerradas.keys) ...resultadosDe(j),
      ];

  List<FilaClasificacion> get tabla => _tabla ??= clasificacion(amigos, todosLosResultados, config);

  /// Enfrentamientos de jornadas anteriores que siguen pendientes por aplazados.
  int get pendientes => [
        for (final j in cerradas.keys)
          if (j != jornada) ...resultadosDe(j).where((r) => r.pendiente),
      ].length;

  EstadoAlbum estadoAlbum(String participante) =>
      reglasAlbum.estado(album[participante] ?? const {}, jugadoresPorEquipo);

  bool tengoCromo(int jugadorId) => album[yo]?.contains(jugadorId) ?? false;

  int presupuesto(String participante) => presupuestoDe(
        tabla.firstWhere((f) => f.participante == participante),
        config,
        estadoAlbum(participante).millonesExtra,
      );

  int get miPresupuesto => presupuesto(yo);
  int get gastado => costeAlineacion(miAlineacion);
  List<String> get errores => erroresAlineacion(miAlineacion, miPresupuesto);

  List<Jugador> get miGuardada => _ids(guardada ?? const []);

  /// true si el 11 del campo es distinto del guardado.
  bool get hayCambios {
    final g = guardada;
    if (g == null) return miAlineacion.isNotEmpty;
    final ahora = miAlineacion.map((j) => j.id).toSet();
    return ahora.length != g.length || !ahora.containsAll(g);
  }

  bool get puedeGuardar => !cerrada && errores.isEmpty && hayCambios;

  // ---- Empezar ------------------------------------------------------------------

  /// Repetición: empieza en la jornada 1 de LaLiga con lo ya jugado.
  /// Directo: empieza en la próxima jornada real que no haya empezado.
  void empezar({required bool enDirecto}) {
    semilla = Random().nextInt(1 << 30);
    directo = enDirecto;
    if (enDirecto) {
      var j = jornadaRealEnCurso;
      if (j <= jornadasLaLiga && datosLiga.inicioJornada(j).isBefore(DateTime.now())) j++;
      inicio = j;
    } else {
      inicio = 1;
    }
    jornada = 1;
    cerradas = {};
    guardada = null;
    album = {};
    nuevosCromos = [];
    equiposCompletadosAhora = {};
    albumCompletadoAhora = false;
    huecos.clear();
    _ajustarHuecos();
    empezada = true;
    _cambio();
  }

  // ---- Alineación -------------------------------------------------------------

  int cuantosPor(Posicion p) => switch (p) {
        Posicion.portero => 1,
        Posicion.defensa => formacion.defensas,
        Posicion.medio => formacion.medios,
        Posicion.delantero => formacion.delanteros,
      };

  void _ajustarHuecos() {
    for (final p in Posicion.values) {
      final actuales = [...?huecos[p]?.whereType<Jugador>()];
      final n = cuantosPor(p);
      huecos[p] = [for (var i = 0; i < n; i++) i < actuales.length ? actuales[i] : null];
    }
  }

  void cambiarFormacion(Formacion f) {
    if (cerrada) return;
    formacion = f;
    _ajustarHuecos();
    _cambio();
  }

  void ponerJugador(Posicion p, int hueco, Jugador? j) {
    if (cerrada) return;
    huecos[p]![hueco] = j;
    _cambio();
  }

  void autocompletar() {
    if (cerrada) return;
    final nueva = alineacionAleatoria(miPresupuesto, Random(), formacion: formacion, fijos: miAlineacion);
    for (final p in Posicion.values) {
      huecos[p] = [...nueva.where((j) => j.posicion == p)];
    }
    _ajustarHuecos();
    _cambio();
  }

  void vaciar() {
    if (cerrada) return;
    huecos.clear();
    _ajustarHuecos();
    _cambio();
  }

  /// Guarda tu 11 para la jornada (se puede volver a guardar hasta que empiece).
  void guardarAlineacion() {
    if (!puedeGuardar) return;
    guardada = [for (final j in miAlineacion) j.id];
    _cambio();
  }

  /// Vuelve a poner en el campo el 11 guardado.
  void descartarCambios() {
    if (cerrada) return;
    _ponerEnCampo(miGuardada);
    _cambio();
  }

  void _ponerEnCampo(List<Jugador> once) {
    if (once.length == 11) formacion = formacionDe(once) ?? formacion;
    huecos.clear();
    for (final j in once) {
      (huecos[j.posicion] ??= []).add(j);
    }
    _ajustarHuecos();
  }

  // ---- Empezar la jornada y avanzar ------------------------------------------

  /// Empieza la jornada: se fijan los 11 guardados (el tuyo y los de los
  /// demás) y se desbloquean sus cromos. En directo pasa solo al empezar el
  /// primer partido real; en la repetición lo hace el botón "Jugar jornada".
  /// Si no guardaste ningún 11, juegas sin jugadores (0 puntos).
  void empezarJornada() {
    if (cerrada || finTemporada) return;
    final azar = Random(semilla + jornada * 31);
    final mio = miGuardada;
    final lineas = <String, List<int>>{
      yo: [if (erroresAlineacion(mio, miPresupuesto).isEmpty) ...mio.map((j) => j.id)],
    };
    for (final a in amigos) {
      if (a != yo) lineas[a] = alineacionAleatoria(presupuesto(a), azar).map((j) => j.id).toList();
    }
    final antes = estadoAlbum(yo);
    nuevosCromos = [for (final id in lineas[yo]!) if (!tengoCromo(id)) id];
    for (final e in lineas.entries) {
      (album[e.key] ??= {}).addAll(e.value);
    }
    cerradas[jornada] = lineas;
    _ponerEnCampo(mio);
    final despues = estadoAlbum(yo);
    equiposCompletadosAhora = despues.equiposCompletos.difference(antes.equiposCompletos);
    albumCompletadoAhora = despues.albumCompleto && !antes.albumCompleto;
    _cambio();
  }

  void siguienteJornada() {
    if (!puedeAvanzar) return;
    jornada++;
    nuevosCromos = [];
    equiposCompletadosAhora = {};
    albumCompletadoAhora = false;
    _cambio();
  }

  /// En directo, cuando empieza la jornada real se empieza la nuestra sola.
  void comprobarCierreAutomatico() {
    final c = cierre;
    if (empezada && directo && !cerrada && c != null && DateTime.now().isAfter(c)) {
      empezarJornada();
    }
  }

  /// Avisar a la pantalla de que los datos de LaLiga han cambiado.
  void datosActualizados() {
    comprobarCierreAutomatico();
    notifyListeners();
  }

  // ---- Guardar y cargar -------------------------------------------------------

  void _cambio() {
    notifyListeners();
    _guardar();
  }

  Future<void> cargar() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final texto = _prefs!.getString(_clave);
      if (texto == null) return;
      final m = jsonDecode(texto) as Map<String, dynamic>;
      if (m['temporada'] != datosLiga.temporada) return; // temporada nueva: liga nueva
      empezada = true;
      semilla = m['semilla'] as int;
      inicio = m['inicio'] as int;
      directo = m['directo'] as bool;
      jornada = m['jornada'] as int;
      formacion = formacionesValidas.firstWhere((f) => f.nombre == m['formacion'], orElse: () => formacion);
      huecos.clear();
      for (final j in _ids((m['alineacion'] as List).cast<int>())) {
        (huecos[j.posicion] ??= []).add(j);
      }
      _ajustarHuecos();
      guardada = (m['guardada'] as List?)?.cast<int>();
      cerradas = {
        for (final e in (m['cerradas'] as Map).entries)
          int.parse(e.key as String): {
            for (final l in (e.value as Map).entries) l.key as String: (l.value as List).cast<int>(),
          },
      };
      album = {
        for (final e in (m['album'] as Map).entries) e.key as String: {...(e.value as List).cast<int>()},
      };
      nuevosCromos = (m['nuevos'] as List).cast<int>();
      equiposCompletadosAhora = {...(m['completados'] as List).cast<int>()};
      albumCompletadoAhora = m['albumCompletado'] == true;
      // Si los precios han cambiado y el 11 guardado ya no cabe, hay que rehacerlo.
      if (guardada != null && erroresAlineacion(miGuardada, miPresupuesto).isNotEmpty) guardada = null;
      comprobarCierreAutomatico();
      notifyListeners();
    } catch (e) {
      debugPrint('No se pudo cargar la partida: $e');
    }
  }

  void _guardar() {
    _prefs?.setString(
      _clave,
      jsonEncode({
        'temporada': datosLiga.temporada,
        'semilla': semilla,
        'inicio': inicio,
        'directo': directo,
        'jornada': jornada,
        'formacion': formacion.nombre,
        'alineacion': [for (final j in miAlineacion) j.id],
        'guardada': guardada,
        'cerradas': {
          for (final e in cerradas.entries) '${e.key}': e.value,
        },
        'album': {for (final e in album.entries) e.key: e.value.toList()},
        'nuevos': nuevosCromos,
        'completados': equiposCompletadosAhora.toList(),
        'albumCompletado': albumCompletadoAhora,
      }),
    );
  }
}
