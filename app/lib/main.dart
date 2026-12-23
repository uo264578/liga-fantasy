import 'package:material_ui/material_ui.dart';

import 'datos/auto.dart';
import 'datos/laliga.dart';
import 'estado/partida.dart';
import 'online/config.dart';
import 'pantallas/online.dart';
import 'pantallas/bienvenida.dart';
import 'pantallas/album.dart';
import 'pantallas/alineacion.dart';
import 'pantallas/clasificacion.dart';
import 'pantallas/normas.dart';
import 'pantallas/jornada.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await cargarDatosLiga();
  final partida = Partida(servidor: await crearServidor());
  await partida.cargar();
  runApp(LigaFantasyApp(partida));
  // Resultados y puntos al momento mientras la app está abierta.
  ActualizadorAuto(partida).empezar();
}

const colorFondo = Color(0xFF111827);
const colorPanel = Color(0xFF1F2937);
const colorOro = Color(0xFFF2C94C);
const colorVerde = Color(0xFF2EAD5B);
const colorRojo = Color(0xFFD64545);
const titulo = TextStyle(fontFamily: 'Lilita');

class LigaFantasyApp extends StatelessWidget {
  const LigaFantasyApp(this.partida, {super.key});
  final Partida partida;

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
      home: Inicio(partida),
    );
  }
}

class Inicio extends StatefulWidget {
  const Inicio(this.partida, {super.key});
  final Partida partida;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int pestana = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.partida,
      builder: (context, _) {
        final p = widget.partida;
        if (p.esOnline && !p.empezada) return SalaEspera(p);
        if (!p.empezada) return Bienvenida(p);
        final pantallas = [
          PantallaAlineacion(p, irAJornada: () => setState(() => pestana = 1)),
          PantallaJornada(p, irAAlineacion: () => setState(() => pestana = 0)),
          PantallaAlbum(p),
          PantallaClasificacion(p),
          const PantallaNormas(),
        ];
        return Scaffold(
          body: SafeArea(child: pantallas[pestana]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: pestana,
            onDestinationSelected: (i) => setState(() => pestana = i),
            backgroundColor: colorPanel,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.sports_soccer), label: 'Alineación'),
              NavigationDestination(icon: Icon(Icons.flash_on), label: 'Jornada'),
              NavigationDestination(icon: Icon(Icons.collections_bookmark), label: 'Álbum'),
              NavigationDestination(icon: Icon(Icons.emoji_events), label: 'Clasificación'),
              NavigationDestination(icon: Icon(Icons.menu_book), label: 'Normas'),
            ],
          ),
        );
      },
    );
  }
}
