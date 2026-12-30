import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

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
    this.publica = false,
  });

  /// Liga pública: entra cualquiera (hasta [maxPublica]) mientras no haya
  /// empezado su primera jornada. No tiene sala de espera ni la empieza nadie.
  final bool publica;
  static const maxPublica = 20;

  /// Ya se juega: empezada por quien la creó, o pública.
  bool get jugando => empezada || publica;

  /// En una pública todavía puede entrar gente (y cambiar los rivales).
  bool abiertaEn(DateTime ahora) {
    final c = cierres[inicio];
    return publica && miembros.length < maxPublica && c != null && ahora.isBefore(c);
  }

  /// Semana de fotos en curso: la última jornada de LaLiga que ya ha
  /// empezado (o la primera de la liga si aún no ha empezado ninguna).
  int semanaEn(DateTime ahora) {
    var s = inicio;
    for (final e in cierres.entries) {
      if (!ahora.isBefore(e.value) && e.key > s) s = e.key;
    }
    return s;
  }

  /// Hasta cuándo se suben fotos y se vota en la semana [j]: hasta que
  /// empieza la jornada siguiente (la última, una semana más).
  DateTime? finSemana(int j) => cierres[j + 1] ?? cierres[j]?.add(const Duration(days: 7));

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

/// Una foto (meme) subida a la liga para la foto de la semana.
class FotoLiga {
  const FotoLiga({required this.id, required this.uid, required this.jornada, required this.imagen, required this.fecha});
  final String id;
  final String uid;
  final int jornada;
  final Uint8List imagen;
  final DateTime fecha;
}

/// Las fotos, votos y denuncias de una semana.
class SemanaFotos {
  const SemanaFotos({required this.jornada, this.fotos = const [], this.votos = const {}, this.denuncias = const {}});
  final int jornada;
  final List<FotoLiga> fotos;

  /// uid -> foto votada (un voto por persona; se puede cambiar).
  final Map<String, String> votos;

  /// foto -> quién la ha denunciado.
  final Map<String, Set<String>> denuncias;

  /// Fotos que se suben como máximo por persona y semana.
  static const maxPorPersona = 2;

  /// Con estas denuncias una foto se oculta para todos: 3, o la mitad de la
  /// liga si es pequeña.
  static int umbralDenuncias(int miembros) => min(3, max(1, (miembros / 2).ceil()));

  bool oculta(String fotoId, int miembros) => (denuncias[fotoId]?.length ?? 0) >= umbralDenuncias(miembros);

  int votosDe(String fotoId) => votos.values.where((f) => f == fotoId).length;

  List<FotoLiga> visibles(int miembros) => [
        for (final f in fotos)
          if (!oculta(f.id, miembros)) f,
      ]..sort((a, b) => a.fecha.compareTo(b.fecha));

  /// La foto con más votos (al menos uno). Empate: la que se subió antes.
  FotoLiga? ganadora(int miembros) {
    FotoLiga? mejor;
    var max = 0;
    for (final f in visibles(miembros)) {
      final v = votosDe(f.id);
      if (v > max) {
        max = v;
        mejor = f;
      }
    }
    return mejor;
  }
}

/// Lo que necesita la app del servidor. [FirebaseRest] es el de verdad y
/// [ServidorMemoria] uno de mentira para las pruebas.
abstract class ServidorLiga {
  /// Identifica al usuario (lo crea la primera vez) y devuelve su uid.
  Future<String> entrar();

  /// El correo de la cuenta con la que has entrado (null si no has entrado
  /// con correo).
  String? get correo;

  /// Crea una cuenta con correo y contraseña. Si ya eras un usuario sin
  /// correo, se le pone el correo y sigues siendo el mismo (no pierdes tu liga).
  Future<String> registrarse(String correo, String contrasena);

  /// Entra con tu cuenta (por ejemplo, en otro móvil) y devuelve tu uid.
  Future<String> iniciarSesion(String correo, String contrasena);

  /// Manda un correo para poner una contraseña nueva.
  Future<void> recuperarContrasena(String correo);

  /// Olvida la cuenta en este móvil.
  Future<void> cerrarSesion();

  /// Las ligas online en las que estás (para recuperarlas al entrar en otro móvil).
  Future<List<String>> leerMisLigas();
  Future<void> guardarMisLigas(List<String> codigos);

  /// Te mete en una liga pública que empiece en la jornada [inicio] y tenga
  /// sitio; si no hay ninguna, crea una nueva con esos [cierres].
  Future<LigaOnline> unirseAPublica(String miNombre,
      {required int inicio, required int semilla, required Map<int, DateTime> cierres});

  /// Sube una foto a la semana [jornada] (como mucho [SemanaFotos.maxPorPersona]).
  Future<void> subirFoto(LigaOnline liga, int jornada, Uint8List imagen);
  Future<void> borrarFoto(String codigo, String fotoId);
  Future<SemanaFotos> leerSemana(String codigo, int jornada);
  Future<void> votar(LigaOnline liga, int jornada, String fotoId);
  Future<void> denunciar(LigaOnline liga, int jornada, String fotoId);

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

/// Mensaje en español para los errores de cuentas de Firebase.
String mensajeDeCuenta(String codigo) {
  final c = codigo.split(' ').first.split(':').first.trim();
  return switch (c) {
    'EMAIL_EXISTS' => 'Ya hay una cuenta con ese correo: pulsa «Ya tengo cuenta».',
    'INVALID_LOGIN_CREDENTIALS' || 'INVALID_PASSWORD' || 'EMAIL_NOT_FOUND' => 'Correo o contraseña incorrectos.',
    'WEAK_PASSWORD' => 'La contraseña tiene que tener al menos 6 caracteres.',
    'INVALID_EMAIL' || 'MISSING_EMAIL' => 'Ese correo no es válido.',
    'MISSING_PASSWORD' => 'Falta la contraseña.',
    'TOO_MANY_ATTEMPTS_TRY_LATER' => 'Demasiados intentos. Espera un poco y vuelve a probar.',
    'USER_DISABLED' => 'Esta cuenta está desactivada.',
    'OPERATION_NOT_ALLOWED' => 'El acceso con correo no está activado en Firebase.',
    'CREDENTIAL_TOO_OLD_LOGIN_AGAIN' || 'TOKEN_EXPIRED' => 'Vuelve a entrar con tu cuenta.',
    _ => 'No se pudo: $codigo',
  };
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
      Uint8List b => {'bytesValue': base64Encode(b)},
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
  if (v.containsKey('bytesValue')) return base64Decode(v['bytesValue'] as String);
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
      'publica': l.publica,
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
      publica: c['publica'] == true,
    );

FotoLiga fotoDeCampos(String id, Map<String, Object?> c) => FotoLiga(
      id: id,
      uid: c['uid'] as String,
      jornada: c['jornada'] as int,
      imagen: c['imagen'] as Uint8List,
      fecha: c['fecha'] as DateTime,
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
  }) : _cliente = cliente ?? http.Client() {
    _leerSesion(sesion);
  }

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
  String? _correo;
  DateTime _caduca = DateTime(2000);

  String? get uid => _uid;

  @override
  String? get correo => _correo;

  /// Lo que se guarda en el móvil: token de refresco y correo.
  String get _sesion => jsonEncode({'r': _refresco, if (_correo != null) 'c': _correo});

  void _leerSesion(String? s) {
    if (s == null || s.isEmpty) return;
    if (s.startsWith('{')) {
      final m = jsonDecode(s) as Map<String, dynamic>;
      _refresco = m['r'] as String?;
      _correo = m['c'] as String?;
    } else {
      _refresco = s; // versión anterior: solo el token
    }
  }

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

  void _guardarToken(String token, String refresco, String uid, int segundos, {String? correo}) {
    _token = token;
    _uid = uid;
    _caduca = DateTime.now().add(Duration(seconds: segundos - 120));
    final antes = _sesion;
    _refresco = refresco;
    if (correo != null) _correo = correo;
    if (_sesion != antes) alCambiarSesion?.call(_sesion);
  }

  Future<Map<String, dynamic>> _cuenta(String ruta, Map<String, dynamic> cuerpo) async {
    final res = await _cliente.post(_auth('identitytoolkit.googleapis.com/v1/accounts:$ruta'),
        headers: {'Content-Type': 'application/json'}, body: jsonEncode(cuerpo));
    if (res.statusCode != 200) throw ErrorServidor(mensajeDeCuenta(_mensaje(res)));
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  void _tokenDeCuenta(Map<String, dynamic> r, String correo) => _guardarToken(
      r['idToken'] as String, r['refreshToken'] as String, r['localId'] as String, int.parse('${r['expiresIn']}'),
      correo: correo);

  @override
  Future<String> registrarse(String correo, String contrasena) async {
    final c = correo.trim().toLowerCase();
    if (_refresco != null && _correo == null) {
      // Ya era un usuario sin correo: se le pone el correo (mismo uid).
      await entrar();
      _tokenDeCuenta(
          await _cuenta('update', {'idToken': _token, 'email': c, 'password': contrasena, 'returnSecureToken': true}), c);
    } else {
      _tokenDeCuenta(await _cuenta('signUp', {'email': c, 'password': contrasena, 'returnSecureToken': true}), c);
    }
    return _uid!;
  }

  @override
  Future<String> iniciarSesion(String correo, String contrasena) async {
    final c = correo.trim().toLowerCase();
    _tokenDeCuenta(
        await _cuenta('signInWithPassword', {'email': c, 'password': contrasena, 'returnSecureToken': true}), c);
    return _uid!;
  }

  @override
  Future<void> recuperarContrasena(String correo) =>
      _cuenta('sendOobCode', {'requestType': 'PASSWORD_RESET', 'email': correo.trim().toLowerCase()});

  @override
  Future<void> cerrarSesion() async {
    _token = _uid = _refresco = _correo = null;
    _caduca = DateTime(2000);
    alCambiarSesion?.call('');
  }

  @override
  Future<List<String>> leerMisLigas() async {
    final uid = await entrar();
    final r = await _pedir('GET', 'usuarios/$uid');
    if (r.statusCode == 404) return [];
    if (r.statusCode != 200) throw ErrorServidor('No se pudo leer tu cuenta (${r.statusCode}): ${_mensaje(r)}');
    final c = leerCampos(jsonDecode(r.body) as Map<String, dynamic>);
    return {
      ...[for (final x in (c['ligas'] as List?) ?? const []) '$x'],
      if (c['liga'] is String) c['liga'] as String, // versión anterior: una sola liga
    }.toList();
  }

  @override
  Future<void> guardarMisLigas(List<String> codigos) async {
    final uid = await entrar();
    final r = await _pedir('PATCH', 'usuarios/$uid', cuerpo: {
      'fields': camposFirestore({'ligas': codigos, 'liga': null}),
    });
    if (r.statusCode != 200) throw ErrorServidor('No se pudo guardar tus ligas (${r.statusCode}): ${_mensaje(r)}');
  }

  /// Consulta (runQuery) sobre una colección: [padre] es '' o 'ligas/ABC'.
  Future<List<(String, Map<String, Object?>)>> _consulta(String padre, String coleccion, Map<String, Object> igual) async {
    final filtros = [
      for (final e in igual.entries)
        {
          'fieldFilter': {
            'field': {'fieldPath': e.key},
            'op': 'EQUAL',
            'value': aFirestore(e.value),
          },
        },
    ];
    final r = await _pedir('POST', '$padre:runQuery', cuerpo: {
      'structuredQuery': {
        'from': [
          {'collectionId': coleccion},
        ],
        'where': filtros.length == 1
            ? filtros.first
            : {
                'compositeFilter': {'op': 'AND', 'filters': filtros},
              },
      },
    });
    if (r.statusCode != 200) throw ErrorServidor('No se pudo consultar $coleccion (${r.statusCode}): ${_mensaje(r)}');
    return [
      for (final x in jsonDecode(r.body) as List)
        if ((x as Map)['document'] case final Map d)
          ((d['name'] as String).split('/').last, leerCampos(d.cast<String, dynamic>())),
    ];
  }

  @override
  Future<LigaOnline> unirseAPublica(String miNombre,
      {required int inicio, required int semilla, required Map<int, DateTime> cierres}) async {
    final uid = await entrar();
    final ahora = DateTime.now();
    final candidatas = [
      for (final (codigo, c) in await _consulta('', 'ligas', {'publica': true, 'inicio': inicio}))
        ligaDeCampos(codigo, c),
    ];
    final mia = candidatas.where((l) => l.miembros.containsKey(uid)).firstOrNull;
    if (mia != null) return mia;
    // Primero las que tienen más gente, para llenarlas antes de abrir otra.
    final abiertas = [
      for (final l in candidatas)
        if (l.abiertaEn(ahora.add(const Duration(seconds: 10)))) l,
    ]..sort((a, b) => b.miembros.length.compareTo(a.miembros.length));
    for (final l in abiertas) {
      try {
        return await unirse(l.codigo, miNombre);
      } on ErrorServidor {
        // Se ha llenado justo ahora: probar la siguiente.
      }
    }
    for (var intento = 0; intento < 5; intento++) {
      final codigo = codigoAleatorio();
      final liga = LigaOnline(
        codigo: codigo,
        nombre: 'Liga pública $codigo',
        creador: uid,
        miembros: {uid: nombreLibre(miNombre, const [])},
        inicio: inicio,
        semilla: semilla,
        cierres: {for (final e in cierres.entries) e.key: _alSegundo(e.value)},
        publica: true,
      );
      final r = await _pedir('POST', 'ligas', q: {'documentId': codigo}, cuerpo: {'fields': ligaAFirestore(liga)});
      if (r.statusCode == 200) return liga;
      if (r.statusCode != 409) throw ErrorServidor('No se pudo crear la liga pública (${r.statusCode}): ${_mensaje(r)}');
    }
    throw ErrorServidor('No se pudo crear la liga pública: inténtalo otra vez');
  }

  @override
  Future<void> subirFoto(LigaOnline liga, int jornada, Uint8List imagen) async {
    final uid = await entrar();
    for (var n = 1; n <= SemanaFotos.maxPorPersona; n++) {
      // Con "commit" la fecha la pone el servidor (así nadie la puede falsear).
      final r = await _pedir('POST', ':commit', cuerpo: {
        'writes': [
          {
            'update': {
              'name': 'projects/$projectId/databases/(default)/documents/ligas/${liga.codigo}/fotos/j${jornada}_${uid}_$n',
              'fields': camposFirestore({'uid': uid, 'jornada': jornada, 'imagen': imagen}),
            },
            'currentDocument': {'exists': false},
            'updateTransforms': [
              {'fieldPath': 'fecha', 'setToServerValue': 'REQUEST_TIME'},
            ],
          },
        ],
      });
      if (r.statusCode == 200) return;
      final m = _mensaje(r);
      if (r.statusCode == 409 || m.contains('ALREADY_EXISTS') || m.contains('already exists')) continue;
      if (r.statusCode == 403) throw ErrorServidor('Ya no se pueden subir fotos a esta semana');
      throw ErrorServidor('No se pudo subir la foto (${r.statusCode}): $m');
    }
    throw ErrorServidor('Ya has subido ${SemanaFotos.maxPorPersona} fotos esta semana: borra una para subir otra');
  }

  @override
  Future<void> borrarFoto(String codigo, String fotoId) async {
    final r = await _pedir('DELETE', 'ligas/$codigo/fotos/$fotoId');
    if (r.statusCode != 200) throw ErrorServidor('No se pudo borrar la foto (${r.statusCode}): ${_mensaje(r)}');
  }

  @override
  Future<SemanaFotos> leerSemana(String codigo, int jornada) async {
    final fotos = await _consulta('ligas/$codigo', 'fotos', {'jornada': jornada});
    final votos = await _consulta('ligas/$codigo', 'votos', {'jornada': jornada});
    final denuncias = await _consulta('ligas/$codigo', 'denuncias', {'jornada': jornada});
    final porFoto = <String, Set<String>>{};
    for (final (_, d) in denuncias) {
      (porFoto[d['foto'] as String] ??= {}).add(d['uid'] as String);
    }
    return SemanaFotos(
      jornada: jornada,
      fotos: [for (final (id, c) in fotos) fotoDeCampos(id, c)],
      votos: {for (final (_, v) in votos) v['uid'] as String: v['foto'] as String},
      denuncias: porFoto,
    );
  }

  @override
  Future<void> votar(LigaOnline liga, int jornada, String fotoId) async {
    final uid = await entrar();
    final r = await _pedir('PATCH', 'ligas/${liga.codigo}/votos/j${jornada}_$uid', cuerpo: {
      'fields': camposFirestore({'uid': uid, 'jornada': jornada, 'foto': fotoId}),
    });
    if (r.statusCode == 403) throw ErrorServidor('No puedes votar esa foto (o la votación ya ha terminado)');
    if (r.statusCode != 200) throw ErrorServidor('No se pudo votar (${r.statusCode}): ${_mensaje(r)}');
  }

  @override
  Future<void> denunciar(LigaOnline liga, int jornada, String fotoId) async {
    final uid = await entrar();
    final r = await _pedir('PATCH', 'ligas/${liga.codigo}/denuncias/${fotoId}_$uid', cuerpo: {
      'fields': camposFirestore({'uid': uid, 'jornada': jornada, 'foto': fotoId}),
    });
    if (r.statusCode != 200) throw ErrorServidor('No se pudo denunciar la foto (${r.statusCode}): ${_mensaje(r)}');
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
    var uri = Uri.parse(ruta.startsWith(':') || ruta.isEmpty ? '$_base$ruta' : '$_base/$ruta');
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
    if (liga.publica && !liga.abiertaEn(DateTime.now())) throw ErrorServidor('Esa liga pública ya está llena o ha empezado');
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
  ServidorMemoria otro(String uid) => ServidorMemoria(uid, ligas: ligas, alineaciones: alineaciones, ahora: ahora)
    ..cuentas = cuentas
    ..ligasDeUsuario = ligasDeUsuario
    ..fotos = fotos
    ..votos = votos
    ..denuncias = denuncias;

  String uid;
  final Map<String, LigaOnline> ligas;
  final Map<String, List<int>> alineaciones;
  DateTime Function()? ahora;
  DateTime get _ahora => ahora?.call() ?? DateTime.now();

  /// Cuentas de todos los "móviles" que comparten estos datos: correo → (contraseña, uid).
  Map<String, (String, String)> cuentas = {};
  Map<String, List<String>> ligasDeUsuario = {};
  Map<String, Map<String, FotoLiga>> fotos = {}; // liga -> id -> foto
  Map<String, Map<String, (String, int, String)>> votos = {}; // liga -> id -> (uid, jornada, foto)
  Map<String, Map<String, (String, int, String)>> denuncias = {};

  @override
  String? correo;

  @override
  Future<String> entrar() async => uid;

  @override
  Future<String> registrarse(String c, String contrasena) async {
    c = c.trim().toLowerCase();
    if (cuentas.containsKey(c)) throw ErrorServidor(mensajeDeCuenta('EMAIL_EXISTS'));
    if (contrasena.length < 6) throw ErrorServidor(mensajeDeCuenta('WEAK_PASSWORD'));
    cuentas[c] = (contrasena, uid);
    correo = c;
    return uid;
  }

  @override
  Future<String> iniciarSesion(String c, String contrasena) async {
    final cuenta = cuentas[c.trim().toLowerCase()];
    if (cuenta == null || cuenta.$1 != contrasena) throw ErrorServidor(mensajeDeCuenta('INVALID_LOGIN_CREDENTIALS'));
    correo = c.trim().toLowerCase();
    return uid = cuenta.$2;
  }

  @override
  Future<void> recuperarContrasena(String correo) async {}

  @override
  Future<void> cerrarSesion() async => correo = null;

  @override
  Future<List<String>> leerMisLigas() async => [...?ligasDeUsuario[uid]];

  @override
  Future<void> guardarMisLigas(List<String> codigos) async => ligasDeUsuario[uid] = [...codigos];

  @override
  Future<LigaOnline> unirseAPublica(String miNombre,
      {required int inicio, required int semilla, required Map<int, DateTime> cierres}) async {
    final candidatas = ligas.values.where((l) => l.publica && l.inicio == inicio).toList();
    final mia = candidatas.where((l) => l.miembros.containsKey(uid)).firstOrNull;
    if (mia != null) return mia;
    final abiertas = candidatas.where((l) => l.abiertaEn(_ahora)).toList()
      ..sort((a, b) => b.miembros.length.compareTo(a.miembros.length));
    if (abiertas.isNotEmpty) return unirse(abiertas.first.codigo, miNombre);
    final l = LigaOnline(
        codigo: codigoAleatorio(),
        nombre: 'Liga pública',
        creador: uid,
        miembros: {uid: miNombre},
        inicio: inicio,
        semilla: semilla,
        cierres: cierres,
        publica: true);
    return ligas[l.codigo] = l;
  }

  void _miembro(String codigo) {
    if (!(ligas[codigo]?.miembros.containsKey(uid) ?? false)) throw ErrorServidor('No estás en esta liga');
  }

  void _abierta(LigaOnline l, int jornada) {
    final fin = ligas[l.codigo]!.finSemana(jornada);
    if (fin == null || !_ahora.isBefore(fin)) throw ErrorServidor('La votación de esta semana ya ha terminado');
  }

  @override
  Future<void> subirFoto(LigaOnline liga, int jornada, Uint8List imagen) async {
    _miembro(liga.codigo);
    _abierta(liga, jornada);
    final mias = fotos[liga.codigo] ??= {};
    for (var n = 1; n <= SemanaFotos.maxPorPersona; n++) {
      final id = 'j${jornada}_${uid}_$n';
      if (mias.containsKey(id)) continue;
      mias[id] = FotoLiga(id: id, uid: uid, jornada: jornada, imagen: imagen, fecha: _ahora);
      return;
    }
    throw ErrorServidor('Ya has subido ${SemanaFotos.maxPorPersona} fotos esta semana: borra una para subir otra');
  }

  @override
  Future<void> borrarFoto(String codigo, String fotoId) async {
    if (fotos[codigo]?[fotoId]?.uid != uid) throw ErrorServidor('Solo puedes borrar tus fotos');
    fotos[codigo]!.remove(fotoId);
  }

  @override
  Future<SemanaFotos> leerSemana(String codigo, int jornada) async {
    _miembro(codigo);
    final porFoto = <String, Set<String>>{};
    for (final d in (denuncias[codigo] ?? const {}).values) {
      if (d.$2 == jornada) (porFoto[d.$3] ??= {}).add(d.$1);
    }
    return SemanaFotos(
      jornada: jornada,
      fotos: [for (final f in (fotos[codigo] ?? const {}).values) if (f.jornada == jornada) f],
      votos: {
        for (final v in (votos[codigo] ?? const {}).values)
          if (v.$2 == jornada) v.$1: v.$3,
      },
      denuncias: porFoto,
    );
  }

  @override
  Future<void> votar(LigaOnline liga, int jornada, String fotoId) async {
    _miembro(liga.codigo);
    _abierta(liga, jornada);
    final f = fotos[liga.codigo]?[fotoId];
    if (f == null || f.jornada != jornada || f.uid == uid) {
      throw ErrorServidor('No puedes votar esa foto (o la votación ya ha terminado)');
    }
    (votos[liga.codigo] ??= {})['j${jornada}_$uid'] = (uid, jornada, fotoId);
  }

  @override
  Future<void> denunciar(LigaOnline liga, int jornada, String fotoId) async {
    _miembro(liga.codigo);
    (denuncias[liga.codigo] ??= {})['${fotoId}_$uid'] = (uid, jornada, fotoId);
  }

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
    if (l.publica && !l.abiertaEn(_ahora)) throw ErrorServidor('Esa liga pública ya está llena o ha empezado');
    return ligas[l.codigo] = LigaOnline(
        codigo: l.codigo,
        nombre: l.nombre,
        creador: l.creador,
        miembros: {...l.miembros, uid: nombreLibre(miNombre, l.miembros.values)},
        inicio: l.inicio,
        semilla: l.semilla,
        cierres: l.cierres,
        publica: l.publica);
  }

  @override
  Future<LigaOnline> empezarLiga(String codigo,
      {required int inicio, required int semilla, required Map<int, DateTime> cierres}) async {
    final l = ligas[codigo]!;
    if (l.creador != uid || l.publica) throw ErrorServidor('Solo quien creó la liga puede empezarla');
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
