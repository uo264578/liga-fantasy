import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../datos/jugadores.dart';
import 'bots.dart';
import 'simulador.dart';

class ResultadoGuardado {
  const ResultadoGuardado(this.jornada, this.local, this.visitante, this.puntosLocal, this.puntosVisitante);
  final int jornada;
  final String local;
  final String visitante;
  final int puntosLocal;
  final int puntosVisitante;

  ResultadoEnfrentamiento get resultado => ResultadoEnfrentamiento(
        emparejamiento: Emparejamiento(local, visitante),
        puntosLocal: puntosLocal,
        puntosVisitante: puntosVisitante,
        pendiente: false,
      );

  Map<String, dynamic> toJson() =>
      {'j': jornada, 'l': local, 'v': visitante, 'pl': puntosLocal, 'pv': puntosVisitante};

  factory ResultadoGuardado.fromJson(Map<String, dynamic> m) => ResultadoGuardado(
      m['j'] as int, m['l'] as String, m['v'] as String, m['pl'] as int, m['pv'] as int);
}

/// Estado de la liga de prueba (todo en el móvil, sin servidor todavía).
class Partida extends ChangeNotifier {
  static const yo = 'Tú';
  static const amigos = [yo, 'Jose', 'Ana', 'Luis', 'Marta', 'Sara', 'Dani', 'Lucía', 'Iker', 'Nora'];
  static const _clave = 'liga_prueba_v1';
  static const config = ConfigLiga();
  static const reglasAlbum = ReglasAlbum();
  static final Map<int, List<int>> jugadoresPorEquipo = () {
    final m = <int, List<int>>{};
    for (final j in catalogo) {
      (m[j.equipoId] ??= []).add(j.id);
    }
    return m;
  }();

  int semilla = Random().nextInt(1 << 30);
  int jornada = 1;

  /// true cuando la jornada actual ya se ha jugado (simulado).
  bool jugada = false;
  Formacion formacion = formacionesValidas.firstWhere((f) => f.nombre == '4-3-3');

  /// Mi alineación por huecos: cada línea tiene tantos huecos como pide la
  /// formación; null = hueco vacío.
  Map<Posicion, List<Jugador?>> huecos = {};
  Map<String, List<Jugador>> alineacionesRivales = {};
  List<ResultadoGuardado> resultados = [];
  JornadaSimulada? ultima;

  /// Cromos desbloqueados de cada participante (ids de jugador).
  Map<String, Set<int>> album = {};

  /// Lo que he conseguido en el álbum en la última jornada jugada.
  List<int> nuevosCromos = [];
  Set<int> equiposCompletadosAhora = {};
  bool albumCompletadoAhora = false;

  SharedPreferences? _prefs;

  Partida() {
    _ajustarHuecos();
  }

  Calendario get calendario => Calendario(amigos, semilla);
  JornadaFantasy get jornadaActual => calendario.jornada(jornada);
  Emparejamiento get miEnfrentamiento =>
      jornadaActual.emparejamientos.firstWhere((e) => e.incluye(yo));
  String get rival => miEnfrentamiento.rivalDe(yo)!;

  List<Jugador> get miAlineacion => [
        for (final p in Posicion.values) ...?huecos[p]?.whereType<Jugador>(),
      ];

  List<Jugador> alineacionDe(String participante) =>
      participante == yo ? miAlineacion : (alineacionesRivales[participante] ?? const []);

  List<FilaClasificacion> get tabla =>
      clasificacion(amigos, resultados.map((r) => r.resultado), config);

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

  List<ResultadoGuardado> resultadosDe(int numero) =>
      resultados.where((r) => r.jornada == numero).toList();

  int? puntosDe(Jugador j) => ultima == null ? null : (ultima!.puntos[j.id]?.total ?? 0);

  // ---- Cambios en la alineación ------------------------------------------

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
      huecos[p] = [
        for (var i = 0; i < n; i++) i < actuales.length ? actuales[i] : null,
      ];
    }
  }

  void cambiarFormacion(Formacion f) {
    if (jugada) return;
    formacion = f;
    _ajustarHuecos();
    _cambio();
  }

  void ponerJugador(Posicion p, int hueco, Jugador? j) {
    if (jugada) return;
    huecos[p]![hueco] = j;
    _cambio();
  }

  void autocompletar() {
    if (jugada) return;
    final fijos = miAlineacion;
    final nueva = alineacionAleatoria(miPresupuesto, Random(), formacion: formacion, fijos: fijos);
    for (final p in Posicion.values) {
      huecos[p] = [...nueva.where((j) => j.posicion == p)];
    }
    _ajustarHuecos();
    _cambio();
  }

  void vaciar() {
    if (jugada) return;
    huecos.clear();
    _ajustarHuecos();
    _cambio();
  }

  // ---- Jornadas -------------------------------------------------------------

  /// Simula la jornada de LaLiga y resuelve los enfrentamientos.
  void jugarJornada() {
    if (jugada || errores.isNotEmpty) return;
    final azar = Random(semilla + jornada * 31);
    alineacionesRivales = {
      for (final a in amigos)
        if (a != yo) a: alineacionAleatoria(presupuesto(a), azar),
    };
    final simulada = simularJornada(semilla, jornada);
    final puntosJornada = PuntosJornada(
      estadoPorEquipo: {
        for (final p in simulada.partidos) ...{
          p.localId: EstadoPartidoReal.terminado,
          p.visitanteId: EstadoPartidoReal.terminado,
        },
      },
      puntosPorJugador: simulada.puntos,
    );
    final alineaciones = {for (final a in amigos) a: alineacionDe(a)};
    for (final e in jornadaActual.emparejamientos) {
      final r = resolverEnfrentamiento(e, alineaciones, puntosJornada);
      resultados.add(ResultadoGuardado(jornada, e.local, e.visitante, r.puntosLocal, r.puntosVisitante));
    }
    ultima = simulada;
    jugada = true;

    // Álbum: los 11 alineados se desbloquean.
    final antes = estadoAlbum(yo);
    nuevosCromos = [
      for (final j in miAlineacion)
        if (!tengoCromo(j.id)) j.id,
    ];
    for (final a in amigos) {
      (album[a] ??= {}).addAll(alineacionDe(a).map((j) => j.id));
    }
    final despues = estadoAlbum(yo);
    equiposCompletadosAhora = despues.equiposCompletos.difference(antes.equiposCompletos);
    albumCompletadoAhora = despues.albumCompleto && !antes.albumCompleto;
    _cambio();
  }

  void siguienteJornada() {
    if (!jugada) return;
    jornada++;
    jugada = false;
    ultima = null;
    alineacionesRivales = {};
    nuevosCromos = [];
    equiposCompletadosAhora = {};
    albumCompletadoAhora = false;
    _cambio();
  }

  void reiniciar() {
    album = {};
    nuevosCromos = [];
    equiposCompletadosAhora = {};
    albumCompletadoAhora = false;
    semilla = Random().nextInt(1 << 30);
    jornada = 1;
    jugada = false;
    resultados = [];
    alineacionesRivales = {};
    ultima = null;
    huecos.clear();
    _ajustarHuecos();
    _cambio();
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
      semilla = m['semilla'] as int;
      jornada = m['jornada'] as int;
      formacion = formacionesValidas.firstWhere((f) => f.nombre == m['formacion'],
          orElse: () => formacion);
      huecos.clear();
      final ids = (m['alineacion'] as List).cast<int>();
      for (final j in ids.map((id) => jugadorPorId[id]).whereType<Jugador>()) {
        (huecos[j.posicion] ??= []).add(j);
      }
      _ajustarHuecos();
      resultados = [
        for (final r in m['resultados'] as List) ResultadoGuardado.fromJson(r as Map<String, dynamic>),
      ];
      album = {
        for (final e in (m['album'] as Map? ?? const {}).entries)
          e.key as String: {...(e.value as List).cast<int>()},
      };
      if (m['jugada'] == true) {
        // La simulación es determinista: se recalcula igual para ver los puntos.
        jugada = true;
        ultima = simularJornada(semilla, jornada);
        alineacionesRivales = {
          for (final e in (m['rivales'] as Map? ?? const {}).entries)
            e.key as String: [
              for (final id in (e.value as List).cast<int>()) ?jugadorPorId[id],
            ],
        };
        nuevosCromos = [...(m['nuevos'] as List? ?? const []).cast<int>()];
        equiposCompletadosAhora = {...(m['completados'] as List? ?? const []).cast<int>()};
        albumCompletadoAhora = m['albumCompletado'] == true;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('No se pudo cargar la partida: $e');
    }
  }

  void _guardar() {
    _prefs?.setString(
      _clave,
      jsonEncode({
        'semilla': semilla,
        'jornada': jornada,
        'jugada': jugada,
        'formacion': formacion.nombre,
        'alineacion': [for (final j in miAlineacion) j.id],
        'resultados': [for (final r in resultados) r.toJson()],
        'album': {for (final e in album.entries) e.key: e.value.toList()},
        'rivales': {for (final e in alineacionesRivales.entries) e.key: [for (final j in e.value) j.id]},
        'nuevos': nuevosCromos,
        'completados': equiposCompletadosAhora.toList(),
        'albumCompletado': albumCompletadoAhora,
      }),
    );
  }
}
