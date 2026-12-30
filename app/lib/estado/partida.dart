import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../datos/jugadores.dart';
import '../datos/laliga.dart';
import 'bots.dart';

/// Los modos de juego.
enum ModoLiga {
  amigos('Liga con amigos', 'Crea una liga o únete a la de un amigo con su código.'),
  publica('Liga pública', 'Juega contra gente que no conoces, en ligas de hasta 20.'),
  maquina('Contra la máquina', 'Tú contra 9 rivales de la máquina, en directo.'),
  prueba('Modo prueba', 'Desde la jornada 1, con los partidos ya jugados (temporal, para probar).');

  const ModoLiga(this.titulo, this.descripcion);
  final String titulo;
  final String descripcion;
  bool get online => this == amigos || this == publica;
}

/// Estado de la liga. Puede ser contra amigos de prueba (bots, todo en el
/// móvil) o una liga online con amigos de verdad ([online]). Los puntos
/// salen siempre de los partidos reales de LaLiga, que cada móvil calcula
/// igual con los mismos datos; el servidor solo guarda las ligas y los 11.
class Partida extends ChangeNotifier {
  static const tu = 'Tú';
  static const amigosDePrueba = [tu, 'Jose', 'Ana', 'Luis', 'Marta', 'Sara', 'Dani', 'Lucía', 'Iker', 'Nora'];
  /// Clave de la primera versión (una sola liga por móvil).
  static const claveAntigua = 'liga_real_v1';

  /// Dónde se guarda esta liga en el móvil (cada liga tiene la suya).
  final String clave;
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

  /// Servidor para la liga online (null si la app no tiene Firebase configurado).
  final ServidorLiga? servidor;

  /// La liga online (null si se juega contra los amigos de prueba).
  LigaOnline? online;
  String? miUid;

  bool get esOnline => online != null;

  /// Tu nombre en la liga.
  String get yo => online?.miembros[miUid] ?? tu;

  /// Participantes de la liga (en el mismo orden en todos los móviles).
  List<String> get participantes => online?.participantes ?? amigosDePrueba;

  /// Ocupado hablando con el servidor.
  bool sincronizando = false;

  /// Último error al hablar con el servidor (para enseñarlo).
  String? errorServidor;

  /// Tu 11 guardado está pendiente de subirse al servidor.
  bool pendienteSubir = false;

  /// La hora (se puede cambiar en las pruebas).
  DateTime Function() reloj = DateTime.now;

  Partida({this.servidor, this.clave = claveAntigua}) {
    _ajustarHuecos();
  }

  bool get esPublica => online?.publica ?? false;

  /// Cómo se juega esta liga.
  ModoLiga get modo => esOnline
      ? (esPublica ? ModoLiga.publica : ModoLiga.amigos)
      : (directo ? ModoLiga.maquina : ModoLiga.prueba);

  String get nombre => online?.nombre ?? modo.titulo;

  // ---- Jornadas -------------------------------------------------------------

  int get jornadasLaLiga => datosLiga.jornadas.length;
  int laLigaDe(int j) => inicio + j - 1;
  int get jornadaLaLiga => laLigaDe(jornada);
  bool get finTemporada => jornadaLaLiga > jornadasLaLiga;

  /// Jornada de LaLiga que se está jugando ahora mismo en la vida real.
  int get jornadaRealEnCurso => datosLiga.jornadaEnCurso;

  /// null si todavía no hay al menos 2 (liga pública recién creada).
  Calendario? get calendario => participantes.length < 2 ? null : Calendario(participantes, semilla);
  JornadaFantasy? get jornadaActual => calendario?.jornada(jornada);

  /// null si descansas esta jornada (número impar) o aún no hay rivales.
  Emparejamiento? get miEnfrentamiento => jornadaActual?.emparejamientos.where((e) => e.incluye(yo)).firstOrNull;
  String? get rival => miEnfrentamiento?.rivalDe(yo);

  /// En una liga pública, hasta que empieza su primera jornada puede entrar
  /// más gente y los rivales pueden cambiar.
  bool get rivalProvisional => esPublica && !cerrada && (online!.abiertaEn(reloj()));

  /// Texto del rival para las cabeceras.
  String get textoRival {
    if (participantes.length < 2) return 'Esperando rivales';
    final r = rival;
    if (r == null) return 'Descansas';
    return rivalProvisional ? 'vs $r (?)' : 'vs $r';
  }

  bool get cerrada => cerradas.containsKey(jornada);

  /// Cuándo se cierran las alineaciones (al empezar el primer partido real).
  /// En la liga online manda la hora que guardó la liga en el servidor.
  DateTime? get cierre =>
      finTemporada ? null : online?.cierres[jornadaLaLiga] ?? datosLiga.inicioJornada(jornadaLaLiga);

  /// Se puede pasar a la siguiente cuando la jornada real ha terminado
  /// (los aplazados quedan pendientes y se suman cuando se jueguen).
  bool get puedeAvanzar => cerrada && !finTemporada && datosLiga.jornadaTerminada(jornadaLaLiga);

  // Cachés: se vacían en cada cambio (ver notifyListeners).
  final Map<int, PuntosJornada> _puntos = {};
  List<FilaClasificacion>? _tabla;

  /// La liga que se está viendo: los puntos de temporada de las cartas
  /// (globales) son los suyos.
  static Partida? activa;
  static Object? _claveTemporada;

  void activar() {
    activa = this;
    _actualizarPuntosTemporada();
  }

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
    if (activa != null && !identical(activa, this)) return;
    final antesDe = (!empezada || finTemporada) ? null : datosLiga.inicioJornada(jornadaLaLiga);
    final k = (datosLiga, antesDe);
    if (k == _claveTemporada) return;
    _claveTemporada = k;
    puntosTemporada = datosLiga.puntosTemporada(antesDe: antesDe, reglas: reglas);
  }

  PuntosJornada puntosDe(int j) => _puntos[j] ??= datosLiga.puntosDeJornada(laLigaDe(j), reglas);
  PuntosJornada get puntosActuales => puntosDe(jornada);

  /// Puntos de un jugador en la jornada actual: los definitivos o, si su
  /// partido se está jugando, los provisionales. null si no ha empezado.
  int? puntosJugador(Jugador j) => puntosJugadorEn(jornada, j);
  DesglosePuntos? desgloseJugador(Jugador j) => desgloseEn(jornada, j);

  /// Su partido se está jugando (sus puntos son provisionales).
  bool enJuego(Jugador j) => enJuegoEn(jornada, j);

  /// Lo mismo para cualquier jornada ya empezada (para el historial).
  int? puntosJugadorEn(int n, Jugador j) => cerradas.containsKey(n) ? puntosDe(n).puntosAhoraDe(j) : null;
  DesglosePuntos? desgloseEn(int n, Jugador j) =>
      puntosDe(n).puntosPorJugador[j.id] ?? puntosDe(n).provisionales[j.id];
  bool enJuegoEn(int n, Jugador j) => cerradas.containsKey(n) && puntosDe(n).puntosDe(j) == null && puntosDe(n).enJuego(j);

  /// Hay algún partido de LaLiga en juego o a punto de empezar: conviene
  /// actualizar a menudo.
  bool get hayPartidosAhora => hayPartidosEn(reloj());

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
      for (final e in calendario?.jornada(j).emparejamientos ?? const <Emparejamiento>[])
        resolverEnfrentamiento(e, alineaciones, puntos),
    ];
  }

  ResultadoEnfrentamiento? get miResultado =>
      resultadosDe(jornada).where((r) => r.emparejamiento.incluye(yo)).firstOrNull;

  List<ResultadoEnfrentamiento> get todosLosResultados => [
        for (final j in cerradas.keys) ...resultadosDe(j),
      ];

  List<FilaClasificacion> get tabla => _tabla ??= clasificacion(participantes, todosLosResultados, config);

  /// Presupuesto que tenía [participante] para la jornada [n] (con lo
  /// conseguido en las anteriores). Sirve para comprobar los 11 de los demás.
  int presupuestoAntesDe(String participante, int n) {
    final resultados = [
      for (final j in cerradas.keys)
        if (j < n) ...resultadosDe(j),
    ];
    final fila = clasificacion(participantes, resultados, config).firstWhere((f) => f.participante == participante);
    final cromos = {
      for (final j in cerradas.keys)
        if (j < n) ...?cerradas[j]![participante],
    };
    return presupuestoDe(fila, config, reglasAlbum.estado(cromos, jugadoresPorEquipo).millonesExtra);
  }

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
    online = null;
    miUid = null;
    _reiniciar(enDirecto ? proximaJornadaReal : 1, Random().nextInt(1 << 30), enDirecto);
    empezada = true;
    _cambio();
  }

  /// La próxima jornada de LaLiga que todavía no ha empezado.
  int get proximaJornadaReal {
    var j = jornadaRealEnCurso;
    if (j <= jornadasLaLiga && datosLiga.inicioJornada(j).isBefore(reloj())) j++;
    return j;
  }

  void _reiniciar(int desde, int nuevaSemilla, bool enDirecto) {
    semilla = nuevaSemilla;
    directo = enDirecto;
    inicio = desde;
    jornada = 1;
    pendienteSubir = false;
    errorServidor = null;
    cerradas = {};
    guardada = null;
    album = {};
    nuevosCromos = [];
    equiposCompletadosAhora = {};
    albumCompletadoAhora = false;
    huecos.clear();
    _ajustarHuecos();
  }

  // ---- Liga online --------------------------------------------------------------

  Future<T?> _conServidor<T>(Future<T> Function(ServidorLiga s) f) async {
    final s = servidor;
    if (s == null) throw ErrorServidor('La app no tiene configurado el servidor (mira docs/online.md)');
    sincronizando = true;
    errorServidor = null;
    notifyListeners();
    try {
      return await f(s);
    } catch (e) {
      errorServidor = '$e';
      rethrow;
    } finally {
      sincronizando = false;
      notifyListeners();
    }
  }

  void _entrarEnLiga(LigaOnline liga, String uid) {
    online = liga;
    miUid = uid;
    empezada = false;
    _reiniciar(liga.inicio, liga.semilla, true);
    _cambio();
  }

  Future<void> crearLigaOnline({required String nombreLiga, required String miNombre}) =>
      _conServidor((s) async {
        final uid = await s.entrar();
        _entrarEnLiga(await s.crearLiga(nombreLiga: nombreLiga, miNombre: miNombre), uid);
      });

  Future<void> unirseOnline(String codigo, String miNombre) => _conServidor((s) async {
        final uid = await s.entrar();
        _entrarEnLiga(await s.unirse(codigo.trim().toUpperCase(), miNombre), uid);
        await _sincronizar(s);
      });

  /// Entra en una liga pública con sitio que empiece en la próxima jornada
  /// (o crea una). Hasta 20; los rivales se sortean cuando empieza.
  Future<void> unirseAPublicaOnline(String miNombre) => _conServidor((s) async {
        final uid = await s.entrar();
        final desde = proximaJornadaReal;
        if (desde > jornadasLaLiga) throw ErrorServidor('La temporada ya ha terminado');
        _entrarEnLiga(
            await s.unirseAPublica(miNombre,
                inicio: desde,
                semilla: Random().nextInt(1 << 30),
                cierres: {for (var j = desde; j <= jornadasLaLiga; j++) j: datosLiga.inicioJornada(j)}),
            uid);
        await _sincronizar(s);
      });

  /// Vuelve a abrir en este móvil una liga online en la que ya estabas
  /// (al entrar con tu cuenta). false si ya no estás en ella.
  Future<bool> recuperarOnline(String codigo) async {
    final s = servidor;
    if (s == null) return false;
    final ok = await _conServidor((s) async {
      final uid = await s.entrar();
      final l = await s.leerLiga(codigo);
      if (l == null || !l.miembros.containsKey(uid)) return false;
      _entrarEnLiga(l, uid);
      await _sincronizar(s);
      return true;
    });
    return ok ?? false;
  }

  /// Cuándo empieza la jornada [j] de LaLiga (primer partido).
  DateTime cierreDeJornada(int j) => datosLiga.inicioJornada(j);

  bool get soyCreador => online != null && online!.creador == miUid;

  /// Quien creó la liga la empieza en la próxima jornada real. Desde ese
  /// momento ya no entra nadie más.
  Future<void> empezarLigaOnline() => _conServidor((s) async {
        // Por si se ha apuntado alguien desde la última vez.
        final l = await s.leerLiga(online!.codigo) ?? online!;
        online = l;
        if (l.miembros.length < 2) throw ErrorServidor('Hacen falta al menos 2 jugadores');
        final desde = proximaJornadaReal;
        if (desde > jornadasLaLiga) throw ErrorServidor('La temporada ya ha terminado');
        online = await s.empezarLiga(l.codigo,
            inicio: desde,
            semilla: Random().nextInt(1 << 30),
            cierres: {for (var j = desde; j <= jornadasLaLiga; j++) j: datosLiga.inicioJornada(j)});
        await _sincronizar(s);
      });

  /// Trae del servidor la liga y los 11 de las jornadas que ya han empezado.
  Future<void> sincronizar() async {
    if (!esOnline || sincronizando) return;
    await _conServidor(_sincronizar);
  }

  Future<void> _sincronizar(ServidorLiga s) async {
    final l = await s.leerLiga(online!.codigo);
    if (l == null) throw ErrorServidor('La liga ya no existe en el servidor');
    online = l;
    if (!l.jugando) {
      _cambio();
      return;
    }
    if (!empezada) {
      _reiniciar(l.inicio, l.semilla, true);
      empezada = true;
    }
    if (pendienteSubir) await _subir(s);
    // Ponerse al día: empezar las jornadas cuyo cierre ya pasó y avanzar las
    // que ya terminaron en LaLiga.
    while (!finTemporada) {
      final c = cierre;
      if (c == null || reloj().isBefore(c)) break;
      if (!cerrada || _faltanOnces) await _importarJornada(s, jornada);
      if (!datosLiga.jornadaTerminada(jornadaLaLiga)) break;
      final siguiente = l.cierres[laLigaDe(jornada + 1)];
      if (siguiente == null || reloj().isBefore(siguiente)) break;
      jornada++;
    }
    // En un móvil nuevo: recuperar el 11 que ya tenías guardado.
    if (!finTemporada && !cerrada && guardada == null && miUid != null && _buscadoMiOnce != (miUid, jornada)) {
      _buscadoMiOnce = (miUid, jornada);
      final ids = await alineacionVigente(s, l, jornadaLaLiga, miUid!);
      final once = ids == null ? null : _ids(ids);
      if (once != null && once.length == ids!.length && erroresAlineacion(once, miPresupuesto).isEmpty) {
        guardada = ids;
        _ponerEnCampo(once);
      }
    }
    _cambio();
  }

  /// Para buscar tu 11 en el servidor solo una vez por jornada.
  Object? _buscadoMiOnce;

  /// Alguno no tenía 11 cuando se importó (por si se leyó justo al cierre).
  bool get _faltanOnces => cerradas[jornada]?.values.any((l) => l.isEmpty) ?? true;

  Future<void> _importarJornada(ServidorLiga s, int n) async {
    final l = online!;
    final lineas = <String, List<int>>{};
    for (final e in l.miembros.entries) {
      final ids = await alineacionVigente(s, l, laLigaDe(n), e.key) ?? const [];
      final once = _ids(ids);
      // Un 11 que no cumple las normas (o no cabe en su presupuesto) no puntúa.
      final valido = once.length == ids.length && erroresAlineacion(once, presupuestoAntesDe(e.value, n)).isEmpty;
      lineas[e.value] = valido ? ids : const [];
    }
    _fijarJornada(n, lineas);
  }

  /// Fija los 11 de la jornada [n] y desbloquea sus cromos.
  void _fijarJornada(int n, Map<String, List<int>> lineas) {
    final antes = estadoAlbum(yo);
    final yaTenia = {...?album[yo]};
    for (final e in lineas.entries) {
      (album[e.key] ??= {}).addAll(e.value);
    }
    cerradas[n] = lineas;
    if (n == jornada) {
      nuevosCromos = [for (final id in lineas[yo] ?? const <int>[]) if (!yaTenia.contains(id)) id];
      final despues = estadoAlbum(yo);
      equiposCompletadosAhora = despues.equiposCompletos.difference(antes.equiposCompletos);
      albumCompletadoAhora = despues.albumCompleto && !antes.albumCompleto;
      if (lineas[yo]?.isNotEmpty ?? false) _ponerEnCampo(_ids(lineas[yo]!));
      guardada = lineas[yo]?.isNotEmpty ?? false ? lineas[yo] : guardada;
    }
  }

  Future<void> _subir(ServidorLiga s) async {
    final g = guardada;
    final c = cierre;
    if (g == null || cerrada || finTemporada || c == null || !reloj().isBefore(c)) {
      // Ya no se puede subir: se juega el último 11 que llegó al servidor.
      pendienteSubir = false;
      return;
    }
    await s.guardarAlineacion(online!, jornadaLaLiga, g);
    pendienteSubir = false;
  }

  /// Vuelve a intentar subir tu 11.
  Future<void> reintentarSubida() async {
    if (!esOnline) return;
    await _conServidor(_subir);
    _cambio();
  }

  /// Deja la liga online en este móvil (en el servidor sigues apuntado).
  void salirDeLaLiga() {
    _dejarLiga();
    _cambio();
  }

  void _dejarLiga() {
    online = null;
    miUid = null;
    empezada = false;
    _reiniciar(1, Random().nextInt(1 << 30), false);
  }

  // ---- Foto de la semana -----------------------------------------------------

  /// Fotos de la semana en curso y de la anterior (para la ganadora).
  SemanaFotos? semanaFotos;
  SemanaFotos? semanaAnterior;
  bool cargandoFotos = false;

  /// Semana (jornada de LaLiga) de las fotos que se suben y votan ahora.
  int get semanaActual => online?.semanaEn(reloj()) ?? jornadaLaLiga;

  /// Hasta cuándo se puede subir y votar en la semana actual.
  DateTime? get finVotacion => online?.finSemana(semanaActual);

  int get _miembros => online?.miembros.length ?? 0;

  /// La foto ganadora de la semana pasada (null si no hubo o nadie votó).
  FotoLiga? get fotoDeLaSemana => semanaAnterior?.ganadora(_miembros);

  /// Fotos de esta semana que se ven: sin las ocultas por denuncias ni las
  /// que has denunciado tú.
  List<FotoLiga> get fotosVisibles => [
        for (final f in semanaFotos?.visibles(_miembros) ?? const <FotoLiga>[])
          if (!(semanaFotos!.denuncias[f.id]?.contains(miUid) ?? false)) f,
      ];

  int get misFotos => semanaFotos?.fotos.where((f) => f.uid == miUid).length ?? 0;
  String? get miVoto => semanaFotos?.votos[miUid];

  /// Quién subió una foto (nombre en la liga).
  String autorDe(FotoLiga f) => online?.miembros[f.uid] ?? '?';

  Future<void> cargarFotos() async {
    final s = servidor, l = online;
    if (s == null || l == null || !l.jugando || cargandoFotos) return;
    cargandoFotos = true;
    notifyListeners();
    try {
      final actual = semanaActual;
      semanaFotos = await s.leerSemana(l.codigo, actual);
      if (actual > l.inicio && semanaAnterior?.jornada != actual - 1) {
        semanaAnterior = await s.leerSemana(l.codigo, actual - 1);
      } else if (actual <= l.inicio) {
        semanaAnterior = null;
      }
      errorServidor = null;
    } catch (e) {
      errorServidor = '$e';
    } finally {
      cargandoFotos = false;
      notifyListeners();
    }
  }

  Future<void> _conFotos(Future<void> Function(ServidorLiga s, LigaOnline l) f) async {
    final s = servidor, l = online;
    if (s == null || l == null) return;
    await f(s, l);
    await cargarFotos();
  }

  Future<void> subirFoto(Uint8List imagen) => _conFotos((s, l) => s.subirFoto(l, semanaActual, imagen));
  Future<void> votarFoto(String id) => _conFotos((s, l) => s.votar(l, semanaActual, id));
  Future<void> denunciarFoto(String id) => _conFotos((s, l) => s.denunciar(l, semanaActual, id));
  Future<void> borrarFoto(String id) => _conFotos((s, l) => s.borrarFoto(l.codigo, id));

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
    if (esOnline) {
      pendienteSubir = true;
      reintentarSubida().catchError((_) {});
    }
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
    if (cerrada || finTemporada || esOnline) return;
    final azar = Random(semilla + jornada * 31);
    final mio = miGuardada;
    final lineas = <String, List<int>>{
      yo: [if (erroresAlineacion(mio, miPresupuesto).isEmpty) ...mio.map((j) => j.id)],
    };
    for (final a in participantes) {
      if (a != yo) lineas[a] = alineacionAleatoria(presupuesto(a), azar).map((j) => j.id).toList();
    }
    _fijarJornada(jornada, lineas);
    _ponerEnCampo(mio);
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
    if (empezada && directo && !cerrada && c != null && reloj().isAfter(c)) {
      if (esOnline) {
        sincronizar().catchError((_) {});
      } else {
        empezarJornada();
      }
    }
  }

  /// Avisar a la pantalla de que los datos de LaLiga han cambiado.
  void datosActualizados() {
    comprobarCierreAutomatico();
    // Online, cuando termina la jornada real se pasa sola a la siguiente.
    if (esOnline && puedeAvanzar && !sincronizando) sincronizar().catchError((_) {});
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
      final texto = _prefs!.getString(clave);
      if (texto == null) return;
      final m = jsonDecode(texto) as Map<String, dynamic>;
      if (m['temporada'] != datosLiga.temporada) return; // temporada nueva: liga nueva
      empezada = m['empezada'] as bool? ?? true;
      if (m['online'] != null) {
        final o = m['online'] as Map<String, dynamic>;
        online = ligaDeCampos(o['codigo'] as String, leerCampos({'fields': o['campos']}));
        miUid = o['uid'] as String;
      }
      pendienteSubir = m['pendienteSubir'] == true;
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
      if (esOnline) sincronizar().catchError((_) {});
    } catch (e) {
      debugPrint('No se pudo cargar la partida: $e');
    }
  }

  /// Dónde guardar (para una liga nueva que no se ha cargado).
  void usarPreferencias(SharedPreferences? p) => _prefs ??= p;

  /// Borra esta liga del móvil.
  Future<void> borrarDelMovil() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.remove(clave);
  }

  void _guardar() {
    _prefs?.setString(
      clave,
      jsonEncode({
        'temporada': datosLiga.temporada,
        'empezada': empezada,
        if (online != null)
          'online': {'codigo': online!.codigo, 'uid': miUid, 'campos': ligaAFirestore(online!)},
        'pendienteSubir': pendienteSubir,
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
