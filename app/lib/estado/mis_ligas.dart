import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:motor/motor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'partida.dart';

/// Todas las ligas que juegas en este móvil (con amigos, públicas, contra la
/// máquina y la de prueba) y tu cuenta.
class MisLigas extends ChangeNotifier {
  MisLigas({this.servidor, DateTime Function()? reloj}) : reloj = reloj ?? DateTime.now;

  final ServidorLiga? servidor;
  final DateTime Function() reloj;
  final List<Partida> ligas = [];

  static const _clave = 'mis_ligas_v1';
  SharedPreferences? _prefs;

  /// Ocupado con la cuenta o entrando en una liga.
  bool ocupado = false;

  Partida? deModo(ModoLiga m) => ligas.where((p) => p.modo == m).firstOrNull;
  Partida? conCodigo(String codigo) => ligas.where((p) => p.online?.codigo == codigo.toUpperCase()).firstOrNull;
  bool get hayOnline => ligas.any((p) => p.esOnline);

  Partida _nueva() {
    final p = Partida(servidor: servidor, clave: 'liga_${DateTime.now().microsecondsSinceEpoch}')
      ..reloj = reloj
      ..usarPreferencias(_prefs);
    p.addListener(notifyListeners);
    return p;
  }

  void _anadir(Partida p) {
    if (!ligas.contains(p)) ligas.insert(0, p);
    _guardar();
    notifyListeners();
  }

  Future<void> cargar() async {
    _prefs = await SharedPreferences.getInstance();
    final claves = _prefs!.getStringList(_clave) ??
        // Primera vez con varias ligas: la que había antes.
        [if (_prefs!.containsKey(Partida.claveAntigua)) Partida.claveAntigua];
    for (final c in claves) {
      final p = Partida(servidor: servidor, clave: c)..reloj = reloj;
      await p.cargar();
      if (!p.empezada && !p.esOnline) {
        await p.borrarDelMovil();
        continue;
      }
      p.addListener(notifyListeners);
      ligas.add(p);
    }
    _guardar();
    notifyListeners();
  }

  void _guardar() => _prefs?.setStringList(_clave, [for (final p in ligas) p.clave]);

  /// Apunta en tu cuenta las ligas online de este móvil (para recuperarlas).
  Future<void> _subirCodigos() async {
    final s = servidor;
    if (s == null || s.correo == null) return;
    final codigos = <String>{
      ...await s.leerMisLigas().catchError((_) => <String>[]),
      for (final p in ligas)
        if (p.online != null) p.online!.codigo,
    };
    await s.guardarMisLigas(codigos.toList());
  }

  Future<T> _ocupado<T>(Future<T> Function() f) async {
    ocupado = true;
    notifyListeners();
    try {
      return await f();
    } finally {
      ocupado = false;
      notifyListeners();
    }
  }

  // ---- Nuevas ligas -------------------------------------------------------------

  Future<Partida> crearAmigos({required String nombreLiga, required String miNombre}) => _ocupado(() async {
        final p = _nueva();
        await p.crearLigaOnline(nombreLiga: nombreLiga, miNombre: miNombre);
        _anadir(p);
        await _subirCodigos().catchError((_) {});
        return p;
      });

  Future<Partida> unirseAmigos(String codigo, String miNombre) => _ocupado(() async {
        final ya = conCodigo(codigo.trim());
        if (ya != null) return ya;
        final p = _nueva();
        await p.unirseOnline(codigo, miNombre);
        _anadir(p);
        await _subirCodigos().catchError((_) {});
        return p;
      });

  Future<Partida> unirsePublica(String miNombre) => _ocupado(() async {
        final p = _nueva();
        await p.unirseAPublicaOnline(miNombre);
        final ya = conCodigo(p.online!.codigo);
        if (ya != null) {
          await p.borrarDelMovil();
          return ya;
        }
        _anadir(p);
        await _subirCodigos().catchError((_) {});
        return p;
      });

  /// Contra la máquina (en directo) o el modo prueba (desde la jornada 1).
  /// Si ya tienes una de ese modo, se abre esa.
  Partida empezarLocal({required bool directo}) {
    final ya = deModo(directo ? ModoLiga.maquina : ModoLiga.prueba);
    if (ya != null) return ya;
    final p = _nueva()..empezar(enDirecto: directo);
    _anadir(p);
    return p;
  }

  /// Quita la liga de este móvil (en una online sigues apuntado en el servidor).
  Future<void> quitar(Partida p) async {
    ligas.remove(p);
    p.removeListener(notifyListeners);
    await p.borrarDelMovil();
    _guardar();
    notifyListeners();
    final s = servidor, l = p.online;
    if (s != null && l != null && s.correo != null) {
      try {
        final codigos = await s.leerMisLigas();
        await s.guardarMisLigas([for (final c in codigos) if (c != l.codigo) c]);
      } catch (_) {}
    }
  }

  // ---- Cuenta -------------------------------------------------------------------

  /// El correo con el que has entrado (null si no tienes cuenta en este móvil).
  String? get correo => servidor?.correo;
  bool get conCuenta => correo != null;

  /// Crea tu cuenta. Las ligas online de este móvil quedan en ella.
  Future<void> registrarse(String correo, String contrasena) => _ocupado(() async {
        final s = servidor;
        if (s == null) throw ErrorServidor('La app no tiene configurado el servidor');
        await s.registrarse(correo, contrasena);
        await _subirCodigos().catchError((_) {});
      });

  /// Entra con tu cuenta y recupera tus ligas online con todo lo jugado.
  Future<void> iniciarSesion(String correo, String contrasena) => _ocupado(() async {
        final s = servidor;
        if (s == null) throw ErrorServidor('La app no tiene configurado el servidor');
        final uid = await s.iniciarSesion(correo, contrasena);
        // Las ligas online de otra cuenta no se pueden jugar con esta.
        for (final p in [...ligas]) {
          if (p.esOnline && p.miUid != uid) {
            ligas.remove(p);
            await p.borrarDelMovil();
          }
        }
        for (final codigo in await s.leerMisLigas()) {
          if (conCodigo(codigo) != null) continue;
          final p = _nueva();
          if (await p.recuperarOnline(codigo).catchError((_) => false)) {
            _anadir(p);
          } else {
            await p.borrarDelMovil();
          }
        }
        await _subirCodigos().catchError((_) {});
        _guardar();
      });

  Future<void> recuperarContrasena(String correo) => _ocupado(() async {
        await servidor?.recuperarContrasena(correo);
      });

  /// Sale de la cuenta: las ligas online dejan de verse en este móvil.
  Future<void> cerrarSesion() async {
    await servidor?.cerrarSesion();
    for (final p in [...ligas]) {
      if (p.esOnline) {
        ligas.remove(p);
        p.removeListener(notifyListeners);
        await p.borrarDelMovil();
      }
    }
    _guardar();
    notifyListeners();
  }

  /// Avisa a todas las ligas de que han cambiado los datos de LaLiga.
  void datosActualizados() {
    for (final p in ligas) {
      p.datosActualizados();
    }
  }

  void comprobarCierres() {
    for (final p in ligas) {
      p.comprobarCierreAutomatico();
    }
  }

  @override
  String toString() => jsonEncode([for (final p in ligas) p.clave]);
}
