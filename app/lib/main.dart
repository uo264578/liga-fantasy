import 'package:material_ui/material_ui.dart';

import 'datos/auto.dart';
import 'datos/laliga.dart';
import 'estado/mis_ligas.dart';
import 'online/config.dart';
import 'pantallas/inicio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await cargarDatosLiga();
  final misLigas = MisLigas(servidor: await crearServidor());
  await misLigas.cargar();
  runApp(LigaFantasyApp(misLigas));
  // Resultados y puntos al momento mientras la app está abierta.
  ActualizadorAuto(misLigas).empezar();
}

const colorFondo = Color(0xFF111827);
const colorPanel = Color(0xFF1F2937);
const colorOro = Color(0xFFF2C94C);
const colorVerde = Color(0xFF2EAD5B);
const colorRojo = Color(0xFFD64545);
const titulo = TextStyle(fontFamily: 'Lilita');

class LigaFantasyApp extends StatelessWidget {
  const LigaFantasyApp(this.misLigas, {super.key});
  final MisLigas misLigas;

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: colorOro,
        brightness: Brightness.dark,
        primary: colorOro,
        surface: colorPanel,
      ),
      scaffoldBackgroundColor: colorFondo,
      useMaterial3: true,
    );
    return MaterialApp(
      title: 'Liga Fantasy',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        appBarTheme: const AppBarTheme(
          backgroundColor: colorFondo,
          centerTitle: false,
          titleTextStyle: TextStyle(fontFamily: 'Lilita', fontSize: 24, color: Colors.white),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: colorOro,
            foregroundColor: const Color(0xFF2A1D05),
            textStyle: const TextStyle(fontFamily: 'Lilita', fontSize: 18),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
        ),
      ),
      home: PantallaInicio(misLigas),
    );
  }
}
