import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../estado/mis_ligas.dart';
import 'laliga.dart';

/// Actualiza los datos de LaLiga solo mientras la app está abierta:
/// cada 2 minutos si hay partidos jugándose y cada hora si no. También al
/// abrir la app o volver a ella.
class ActualizadorAuto with WidgetsBindingObserver {
  ActualizadorAuto(this.ligas, {this.actualizar = actualizarDatosLiga});

  final MisLigas ligas;
  final Future<void> Function({void Function(String)? progreso, bool ligero}) actualizar;

  static const conPartidos = Duration(minutes: 2);
  static const sinPartidos = Duration(hours: 1);

  Timer? _timer;
  bool _ocupado = false;
  DateTime? _ultimo;

  /// Avisa cuando cambia (para el indicador "En directo").
  final ValueNotifier<bool> actualizando = ValueNotifier(false);

  void empezar() {
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => comprobar());
    comprobar();
  }

  void parar() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      comprobar(alVolver: true);
    }
  }

  /// Actualiza si toca.
  Future<void> comprobar({bool alVolver = false}) async {
    if (_ocupado) return;
    final ahora = ligas.reloj();
    final ultimo = _ultimo ?? datosLiga.generado;
    final cada = hayPartidosEn(ligas.reloj()) ? conPartidos : sinPartidos;
    final toca = ahora.difference(ultimo) >= cada || (alVolver && ahora.difference(ultimo).inMinutes >= 1);
    if (!toca) {
      ligas.comprobarCierres();
      return;
    }
    _ocupado = true;
    actualizando.value = true;
    try {
      await actualizar(ligero: true);
      _ultimo = ligas.reloj();
      ligas.datosActualizados();
    } catch (e) {
      // Sin conexión: se reintenta en la siguiente vuelta.
      _ultimo = ligas.reloj().subtract(cada - const Duration(minutes: 1));
      debugPrint('Actualización automática fallida: $e');
    } finally {
      _ocupado = false;
      actualizando.value = false;
    }
  }
}
