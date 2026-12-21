import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

/// Liga online guardada en el servidor.
class LigaOnline {
  const LigaOnline({
    required this.codigo,
    required this.nombre,
    required this.creador,
    required this.miembros,
    this.empezada = false,
    this.inicio = 1,
    this.semilla = 0,
    this.cierres = const {},
  });

  /// Código para invitar (también es el id del documento).
  final String codigo;
  final String nombre;

  /// uid de quien la creó (el único que puede empezarla).
  final String creador;

  /// uid -> nombre que se ve en la liga.
  final Map<String, String> miembros;
  final bool empezada;

  /// Jornada de LaLiga en la que empieza.
  final int inicio;
  final int semilla;

  /// Jornada de LaLiga -> cuándo se cierran las alineaciones (empieza el
  /// primer partido). Lo fija quien crea la liga al empezarla, para que
  /// todos usen la misma hora.
  final Map<int, DateTime> cierres;

  /// Nombres ordenados (el orden es el mismo en todos los móviles).
  List<String> get participantes => miembros.values.toList()..sort();

  String? uidDe(String nombre) => miembros.entries.where((e) => e.value == nombre).firstOrNull?.key;
}

/// Lo que necesita la app del servidor. [FirebaseRest] es el de verdad y
/// [ServidorMemoria] uno de mentira para las pruebas.
abstract class ServidorLiga {
  /// Identifica al usuario (lo crea la primera vez) y devuelve su uid.
  Future<String> entrar();

  Future<LigaOnline> crearLiga({required String nombreLiga, required String miNombre});

  /// Se une a la liga con ese código. Falla si no existe o ya empezó.
  Future<LigaOnline> unirse(String codigo, String miNombre);

  Future<LigaOnline?> leerLiga(String codigo);

  /// Solo quien la creó.
  Future<LigaOnline> empezarLiga(String codigo, {required int inicio, required int semilla, required Map<int, DateTime> cierres});

  /// Guarda tu 11 para una jornada de LaLiga (solo antes de su cierre).
  Future<void> guardarAlineacion(LigaOnline liga, int jornadaLaLiga, List<int> ids);

  /// El 11 que guardó [uid] para esa jornada (null si no guardó). Los de los
  /// demás solo se pueden leer cuando ya ha empezado la jornada.
  Future<List<int>?> leerAlineacion(String codigo, int jornadaLaLiga, String uid);
}

class ErrorServidor implements Exception {
  ErrorServidor(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// El 11 con el que juega [uid] la jornada [jornadaLaLiga]: el que guardó
/// para ella o, si no guardó, el último que guardó antes (tu 11 se queda
/// guardado de una jornada a otra).
Future<List<int>?> alineacionVigente(ServidorLiga s, LigaOnline liga, int jornadaLaLiga, String uid) async {
  for (var j = jornadaLaLiga; j >= liga.inicio; j--) {
    final ids = await s.leerAlineacion(liga.codigo, j, uid);
    if (ids != null) return ids;
  }
  return null;
}

const _letras = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
String codigoAleatorio([Random? azar]) {
  final r = azar ?? Random.secure();
  return String.fromCharCodes([for (var i = 0; i < 6; i++) _letras.codeUnitAt(r.nextInt(_letras.length))]);
}

/// Nombre que no esté repetido en la liga ("Ana", "Ana 2"...).
String nombreLibre(String nombre, Iterable<String> usados) {
  final base = nombre.trim().isEmpty ? 'Jugador' : nombre.trim();
  final u = usados.toSet();
  if (!u.contains(base)) return base;
  for (var i = 2;; i++) {
    if (!u.contains('$base $i')) return '$base $i';
  }
}

// ---------------------------------------------------------------------------
// Valores de Firestore (API REST)

Map<String, dynamic> aFirestore(Object? v) => switch (v) {
      null => {'nullValue': null},
      bool b => {'booleanValue': b},
      int i => {'integerValue': '$i'},
      double d => {'doubleValue': d},
      String s => {'stringValue': s},
      DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
      List l => {
          'arrayValue': {'values': [for (final x in l) aFirestore(x)]},
        },
      Map m => {
          'mapValue': {'fields': camposFirestore(m)},
        },
      _ => throw ArgumentError('No se puede guardar $v'),
    };

Map<String, dynamic> camposFirestore(Map m) => {for (final e in m.entries) '${e.key}': aFirestore(e.value)};

Object? deFirestore(Map<String, dynamic> v) {
  if (v.containsKey('stringValue')) return v['stringValue'];
  if (v.containsKey('integerValue')) return int.parse('${v['integerValue']}');
  if (v.containsKey('doubleValue')) return (v['doubleValue'] as num).toDouble();
  if (v.containsKey('booleanValue')) return v['booleanValue'];
  if (v.containsKey('timestampValue')) return DateTime.parse(v['timestampValue'] as String).toUtc();
  if (v.containsKey('arrayValue')) {
    return [for (final x in (v['arrayValue']['values'] as List?) ?? const []) deFirestore(x as Map<String, dynamic>)];
  }
  if (v.containsKey('mapValue')) return leerCampos(v['mapValue'] as Map<String, dynamic>);
  return null;
}

Map<String, Object?> leerCampos(Map<String, dynamic> doc) => {
      for (final e in ((doc['fields'] as Map<String, dynamic>?) ?? const {}).entries)
        e.key: deFirestore(e.value as Map<String, dynamic>),
    };

Map<String, dynamic> ligaAFirestore(LigaOnline l) => camposFirestore({
      'nombre': l.nombre,
      'creador': l.creador,
      'miembros': l.miembros,
      'estado': l.empezada ? 'empezada' : 'abierta',
      'inicio': l.inicio,
      'semilla': l.semilla,
      'cierres': {for (final e in l.cierres.entries) '${e.key}': e.value},
    });

LigaOnline ligaDeCampos(String codigo, Map<String, Object?> c) => LigaOnline(
      codigo: codigo,
      nombre: c['nombre'] as String? ?? codigo,
      creador: c['creador'] as String,
      miembros: {for (final e in ((c['miembros'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      empezada: c['estado'] == 'empezada',
      inicio: c['inicio'] as int? ?? 1,
      semilla: c['semilla'] as int? ?? 0,
      cierres: {
        for (final e in ((c['cierres'] as Map?) ?? const {}).entries) int.parse('${e.key}'): e.value as DateTime,
      },
    );

// ---------------------------------------------------------------------------
// Firebase por REST (sin plugins nativos: funciona en Android, web y Windows)

/// Usuarios anónimos de Firebase Authentication y datos en Cloud Firestore.
class FirebaseRest implements ServidorLiga {
  FirebaseRest({
    required this.apiKey,
    required this.projectId,
    http.Client? cliente,
    this.emulador,
    String? sesion,
    this.alCambiarSesion,
  })  : _cliente = cliente ?? http.Client(),
        _refresco = sesion;

  final String apiKey;
  final String projectId;

  /// "localhost:9099|localhost:8080" para usar los emuladores (auth|firestore).
  final String? emulador;

  /// Se llama con el token de refresco para guardarlo en el móvil.
  final void Function(String sesion)? alCambiarSesion;

  final http.Client _cliente;
  String? _refresco;
  String? _token;
  String? _uid;
  DateTime _caduca = DateTime(2000);

  String? get uid => _uid;

  Uri _auth(String ruta) {
    final e = emulador?.split('|').first;
    return e != null
        ? Uri.parse('http://$e/$ruta?key=$apiKey')
        : Uri.parse('https://$ruta?key=$apiKey');
  }

  String get _base {
    final e = emulador?.split('|').last;
    final host = e != null ? 'http://$e' : 'https://firestore.googleapis.com';
    return '$host/v1/projects/$projectId/databases/(default)/documents';
  }

  @override
  Future<String> entrar() async {
    if (_token != null && DateTime.now().isBefore(_caduca)) return _uid!;
    Map<String, dynamic> r;
    if (_refresco != null) {
      final res = await _cliente.post(_auth('securetoken.googleapis.com/v1/token'),
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {'grant_type': 'refresh_token', 'refresh_token': _refresco!});
      if (res.statusCode == 200) {
        r = jsonDecode(res.body) as Map<String, dynamic>;
        _guardarToken(r['id_token'] as String, r['refresh_token'] as String, r['user_id'] as String,
            int.parse('${r['expires_in']}'));
        return _uid!;
      }
      // Sesión caducada o borrada: se crea un usuario nuevo.
    }
    final res = await _cliente.post(_auth('identitytoolkit.googleapis.com/v1/accounts:signUp'),
        headers: {'Content-Type': 'application/json'}, body: jsonEncode({'returnSecureToken': true}));
    if (res.statusCode != 200) {
      throw ErrorServidor('No se pudo entrar en el servidor (${res.statusCode}). '
          '¿Está activado el acceso anónimo en Firebase? ${_mensaje(res)}');
    }
    r = jsonDecode(res.body) as Map<String, dynamic>;
    _guardarToken(r['idToken'] as String, r['refreshToken'] as String, r['localId'] as String,
        int.parse('${r['expiresIn']}'));
    return _uid!;
  }

  void _guardarToken(String token, String refresco, String uid, int segundos) {
    _token = token;
    _uid = uid;
    _caduca = DateTime.now().add(Duration(seconds: segundos - 120));
    if (refresco != _refresco) {
      _refresco = refresco;
      alCambiarSesion?.call(refresco);
    }
  }

  String _mensaje(http.Response r) {
    try {
      return ((jsonDecode(r.body) as Map)['error'] as Map)['message'] as String;
    } catch (_) {
      return r.body;
    }
  }

  Future<http.Response> _pedir(String metodo, String ruta, {Map<String, dynamic>? cuerpo, Map<String, dynamic>? q}) async {
    await entrar();
    var uri = Uri.parse('$_base/$ruta');
    if (q != null) uri = uri.replace(queryParameters: q);
    final req = http.Request(metodo, uri)
      ..headers['Authorization'] = 'Bearer $_token'
      ..headers['Content-Type'] = 'application/json';
    if (cuerpo != null) req.body = jsonEncode(cuerpo);
    return http.Response.fromStream(await _cliente.send(req));
  }

  @override
  Future<LigaOnline> crearLiga({required String nombreLiga, required String miNombre}) async {
    final uid = await entrar();
    for (var intento = 0; intento < 5; intento++) {
      final liga = LigaOnline(
        codigo: codigoAleatorio(),
        nombre: nombreLiga.trim().isEmpty ? 'Liga' : nombreLiga.trim(),
        creador: uid,
        miembros: {uid: nombreLibre(miNombre, const [])},
      );
      final r = await _pedir('POST', 'ligas', q: {'documentId': liga.codigo}, cuerpo: {'fields': ligaAFirestore(liga)});
      if (r.statusCode == 200) return liga;
      if (r.statusCode != 409) throw ErrorServidor('No se pudo crear la liga (${r.statusCode}): ${_mensaje(r)}');
    }
    throw ErrorServidor('No se pudo crear la liga: inténtalo otra vez');
  }

  @override
  Future<LigaOnline?> leerLiga(String codigo) async {
    final r = await _pedir('GET', 'ligas/${codigo.toUpperCase()}');
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw ErrorServidor('No se pudo leer la liga (${r.statusCode}): ${_mensaje(r)}');
    return ligaDeCampos(codigo.toUpperCase(), leerCampos(jsonDecode(r.body) as Map<String, dynamic>));
  }

  @override
  Future<LigaOnline> unirse(String codigo, String miNombre) async {
    final uid = await entrar();
    final liga = await leerLiga(codigo);
    if (liga == null) throw ErrorServidor('No existe ninguna liga con el código ${codigo.toUpperCase()}');
    if (liga.miembros.containsKey(uid)) return liga;
    if (liga.empezada) throw ErrorServidor('Esa liga ya ha empezado: no se puede entrar');
    final nombre = nombreLibre(miNombre, liga.miembros.values);
    final r = await _pedir('PATCH', 'ligas/${liga.codigo}',
        q: {'updateMask.fieldPaths': 'miembros.`$uid`', 'currentDocument.exists': 'true'},
        cuerpo: {
          'fields': camposFirestore({
            'miembros': {uid: nombre},
          }),
        });
    if (r.statusCode != 200) throw ErrorServidor('No se pudo entrar en la liga (${r.statusCode}): ${_mensaje(r)}');
    return (await leerLiga(liga.codigo))!;
  }

  @override
  Future<LigaOnline> empezarLiga(String codigo,
      {required int inicio, required int semilla, required Map<int, DateTime> cierres}) async {
    final r = await _pedir('PATCH', 'ligas/$codigo', q: {
      'updateMask.fieldPaths': ['estado', 'inicio', 'semilla', 'cierres'],
      'currentDocument.exists': 'true',
    }, cuerpo: {
      'fields': camposFirestore({
        'estado': 'empezada',
        'inicio': inicio,
        'semilla': semilla,
        'cierres': {for (final e in cierres.entries) '${e.key}': _alSegundo(e.value)},
      }),
    });
    if (r.statusCode != 200) throw ErrorServidor('No se pudo empezar la liga (${r.statusCode}): ${_mensaje(r)}');
    return (await leerLiga(codigo))!;
  }

  static DateTime _alSegundo(DateTime t) => DateTime.fromMillisecondsSinceEpoch(
      t.toUtc().millisecondsSinceEpoch ~/ 1000 * 1000,
      isUtc: true);

  @override
  Future<void> guardarAlineacion(LigaOnline liga, int jornadaLaLiga, List<int> ids) async {
    final uid = await entrar();
    final cierre = liga.cierres[jornadaLaLiga];
    if (cierre == null) throw ErrorServidor('La jornada $jornadaLaLiga no tiene hora de cierre');
    final r = await _pedir('PATCH', 'ligas/${liga.codigo}/alineaciones/j${jornadaLaLiga}_$uid', cuerpo: {
      'fields': camposFirestore({'uid': uid, 'jornada': jornadaLaLiga, 'cierre': cierre, 'ids': ids}),
    });
    if (r.statusCode == 403) throw ErrorServidor('La jornada ya ha empezado: ya no se puede cambiar el 11');
    if (r.statusCode != 200) throw ErrorServidor('No se pudo guardar el 11 (${r.statusCode}): ${_mensaje(r)}');
  }

  @override
  Future<List<int>?> leerAlineacion(String codigo, int jornadaLaLiga, String uid) async {
    final r = await _pedir('GET', 'ligas/$codigo/alineaciones/j${jornadaLaLiga}_$uid');
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw ErrorServidor('No se pudo leer un 11 (${r.statusCode}): ${_mensaje(r)}');
    final c = leerCampos(jsonDecode(r.body) as Map<String, dynamic>);
    return [for (final x in (c['ids'] as List? ?? const [])) x as int];
  }
}

// ---------------------------------------------------------------------------
// Servidor de mentira (para las pruebas): mismas reglas que firestore.rules.

class ServidorMemoria implements ServidorLiga {
  ServidorMemoria(this.uid, {Map<String, LigaOnline>? ligas, Map<String, List<int>>? alineaciones, this.ahora})
      : ligas = ligas ?? {},
        alineaciones = alineaciones ?? {};

  /// Otro usuario que comparte los mismos datos (como otro móvil).
  ServidorMemoria otro(String uid) => ServidorMemoria(uid, ligas: ligas, alineaciones: alineaciones, ahora: ahora);

  final String uid;
  final Map<String, LigaOnline> ligas;
  final Map<String, List<int>> alineaciones;
  DateTime Function()? ahora;
  DateTime get _ahora => ahora?.call() ?? DateTime.now();

  @override
  Future<String> entrar() async => uid;

  @override
  Future<LigaOnline> crearLiga({required String nombreLiga, required String miNombre}) async {
    final l = LigaOnline(codigo: codigoAleatorio(), nombre: nombreLiga, creador: uid, miembros: {uid: miNombre});
    return ligas[l.codigo] = l;
  }

  @override
  Future<LigaOnline?> leerLiga(String codigo) async => ligas[codigo.toUpperCase()];

  @override
  Future<LigaOnline> unirse(String codigo, String miNombre) async {
    final l = ligas[codigo.toUpperCase()];
    if (l == null) throw ErrorServidor('No existe ninguna liga con el código $codigo');
    if (l.miembros.containsKey(uid)) return l;
    if (l.empezada) throw ErrorServidor('Esa liga ya ha empezado: no se puede entrar');
    return ligas[l.codigo] = LigaOnline(
        codigo: l.codigo,
        nombre: l.nombre,
        creador: l.creador,
        miembros: {...l.miembros, uid: nombreLibre(miNombre, l.miembros.values)});
  }

  @override
  Future<LigaOnline> empezarLiga(String codigo,
      {required int inicio, required int semilla, required Map<int, DateTime> cierres}) async {
    final l = ligas[codigo]!;
    if (l.creador != uid) throw ErrorServidor('Solo quien creó la liga puede empezarla');
    return ligas[codigo] = LigaOnline(
        codigo: codigo,
        nombre: l.nombre,
        creador: l.creador,
        miembros: l.miembros,
        empezada: true,
        inicio: inicio,
        semilla: semilla,
        cierres: cierres);
  }

  @override
  Future<void> guardarAlineacion(LigaOnline liga, int jornadaLaLiga, List<int> ids) async {
    final l = ligas[liga.codigo]!;
    final cierre = l.cierres[jornadaLaLiga]!;
    if (!_ahora.isBefore(cierre)) throw ErrorServidor('La jornada ya ha empezado: ya no se puede cambiar el 11');
    alineaciones['${l.codigo}/j${jornadaLaLiga}_$uid'] = [...ids];
  }

  @override
  Future<List<int>?> leerAlineacion(String codigo, int jornadaLaLiga, String otroUid) async {
    final ids = alineaciones['$codigo/j${jornadaLaLiga}_$otroUid'];
    if (ids == null) return null;
    if (otroUid != uid && _ahora.isBefore(ligas[codigo]!.cierres[jornadaLaLiga]!)) {
      throw ErrorServidor('Todavía no se puede ver');
    }
    return ids;
  }
}
