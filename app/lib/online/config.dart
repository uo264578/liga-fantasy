import 'package:http/http.dart' as http;
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Datos del proyecto de Firebase para la liga online (mira docs/online.md).
//
// Se sacan de la consola de Firebase: Configuración del proyecto → General →
// "Clave de API web" e "ID del proyecto". No son secretos (van dentro de la
// app); lo que protege los datos son las reglas de firebase/firestore.rules.
//
// También se pueden pasar al ejecutar:
//   flutter run --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_PROJECT_ID=...
const _apiKey = ''; // ← pega aquí la "Clave de API web"
const _projectId = ''; // ← y aquí el "ID del proyecto"

const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY', defaultValue: _apiKey);
const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: _projectId);

/// Para probar con los emuladores: "127.0.0.1:9099|127.0.0.1:8080".
const firebaseEmulador = String.fromEnvironment('FIREBASE_EMULADOR', defaultValue: '');

bool get onlineConfigurado => firebaseApiKey.isNotEmpty && firebaseProjectId.isNotEmpty;

const _claveSesion = 'firebase_sesion_v1';

/// El servidor de la liga online, o null si la app no está configurada.
Future<ServidorLiga?> crearServidor() async {
  if (!onlineConfigurado) return null;
  final prefs = await SharedPreferences.getInstance();
  return FirebaseRest(
    apiKey: firebaseApiKey,
    projectId: firebaseProjectId,
    cliente: http.Client(),
    emulador: firebaseEmulador.isEmpty ? null : firebaseEmulador,
    sesion: prefs.getString(_claveSesion),
    alCambiarSesion: (s) => prefs.setString(_claveSesion, s),
  );
}
