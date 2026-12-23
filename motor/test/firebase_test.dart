// Prueba el cliente de Firebase y las reglas (firebase/firestore.rules)
// contra los emuladores. Solo se ejecuta si está la variable
// FIREBASE_EMULADOR, por ejemplo:
//
//   firebase emulators:exec --only auth,firestore --project demo-liga \
//     "cd motor && FIREBASE_EMULADOR='127.0.0.1:9099|127.0.0.1:8080' dart test test/firebase_test.dart"
import 'dart:io';

import 'package:motor/motor.dart';
import 'package:test/test.dart';

void main() {
  final emulador = Platform.environment['FIREBASE_EMULADOR'];

  FirebaseRest nuevo() => FirebaseRest(apiKey: 'prueba', projectId: 'demo-liga', emulador: emulador);

  group('Firebase (emulador)', skip: emulador == null ? 'sin FIREBASE_EMULADOR' : null, () {
    test('cuentas con correo: registrarse, entrar en otro móvil y recuperar la liga', () async {
      final correo = 'ana${DateTime.now().microsecondsSinceEpoch}@ejemplo.com';
      String? sesionGuardada;
      final movil = FirebaseRest(
          apiKey: 'prueba', projectId: 'demo-liga', emulador: emulador, alCambiarSesion: (s) => sesionGuardada = s);
      // Empezó sin correo y luego se crea la cuenta: sigue siendo el mismo.
      final sinCorreo = await movil.entrar();
      expect(movil.correo, isNull);
      expect(await movil.registrarse(correo, 'secreta1'), sinCorreo);
      expect(movil.correo, correo);
      final liga = await movil.crearLiga(nombreLiga: 'Con cuenta', miNombre: 'Ana');
      await movil.guardarMiLiga(liga.codigo);

      // La sesión guardada en el móvil recuerda el correo.
      final reabierta = FirebaseRest(apiKey: 'prueba', projectId: 'demo-liga', emulador: emulador, sesion: sesionGuardada);
      expect(reabierta.correo, correo);
      expect(await reabierta.entrar(), sinCorreo);

      // Otro móvil: contraseña mala, y luego la buena.
      final otro = nuevo();
      await expectLater(otro.iniciarSesion(correo, 'mala123'),
          throwsA(predicate((e) => '$e' == 'Correo o contraseña incorrectos.')));
      expect(await otro.iniciarSesion(correo.toUpperCase(), 'secreta1'), sinCorreo);
      expect(await otro.leerMiLiga(), liga.codigo);

      // Nadie más puede usar ese correo ni ve tu liga.
      final pepe = nuevo();
      await expectLater(pepe.registrarse(correo, 'otra123'), throwsA(predicate((e) => '$e'.contains('Ya hay una cuenta'))));
      await expectLater(pepe.registrarse('pepe@ejemplo.com', '123'), throwsA(predicate((e) => '$e'.contains('6 caracteres'))));
      expect(await pepe.leerMiLiga(), isNull);
      await pepe.recuperarContrasena(correo);
      await otro.cerrarSesion();
      expect(otro.correo, isNull);
    });

    test('crear, unirse, empezar, guardar y leer 11 con las reglas', () async {
      final ana = nuevo(), luis = nuevo(), intruso = nuevo();
      final uidAna = await ana.entrar();
      final uidLuis = await luis.entrar();
      expect(uidAna, isNot(uidLuis));

      final creada = await ana.crearLiga(nombreLiga: 'Amigos', miNombre: 'Ana');
      expect(creada.miembros, {uidAna: 'Ana'});
      final unida = await luis.unirse(creada.codigo, 'Ana');
      expect(unida.miembros[uidLuis], 'Ana 2', reason: 'el nombre no se repite');

      // Solo quien la creó puede empezarla.
      final ahora = DateTime.now().toUtc();
      final cierres = {
        1: ahora.subtract(const Duration(days: 1)),
        2: ahora.add(const Duration(days: 1)),
        3: ahora.add(const Duration(seconds: 4)),
      };
      await expectLater(luis.empezarLiga(creada.codigo, inicio: 1, semilla: 7, cierres: cierres),
          throwsA(isA<ErrorServidor>()));
      final liga = await ana.empezarLiga(creada.codigo, inicio: 1, semilla: 7, cierres: cierres);
      expect(liga.empezada, isTrue);
      expect(liga.cierres.keys, [1, 2, 3]);

      // Ya no entra nadie más.
      await expectLater(intruso.unirse(liga.codigo, 'Pepe'), throwsA(isA<ErrorServidor>()));

      // La jornada 1 ya empezó: no se puede guardar.
      await expectLater(ana.guardarAlineacion(liga, 1, [1, 2, 3]), throwsA(isA<ErrorServidor>()));

      // Jornada 2: cada uno ve el suyo, pero no el del otro.
      await ana.guardarAlineacion(liga, 2, [10, 11]);
      await ana.guardarAlineacion(liga, 2, [10, 12]); // se puede cambiar
      expect(await ana.leerAlineacion(liga.codigo, 2, uidAna), [10, 12]);
      await expectLater(luis.leerAlineacion(liga.codigo, 2, uidAna), throwsA(isA<ErrorServidor>()));
      expect(await luis.leerAlineacion(liga.codigo, 2, uidLuis), isNull);

      // Un intruso no puede guardar en una liga en la que no está.
      await expectLater(intruso.guardarAlineacion(liga, 2, [1]), throwsA(isA<ErrorServidor>()));

      // Jornada 3: al pasar el cierre ya se ve el 11 del otro.
      await luis.guardarAlineacion(liga, 3, [5, 6, 7]);
      await Future<void>.delayed(const Duration(seconds: 5));
      expect(await ana.leerAlineacion(liga.codigo, 3, uidLuis), [5, 6, 7]);
      await expectLater(luis.guardarAlineacion(liga, 3, [8]), throwsA(isA<ErrorServidor>()));

      // Si no guardaste para una jornada, vale el último 11 que guardaste.
      expect(await alineacionVigente(ana, liga, 3, uidAna), [10, 12]);
      expect(await alineacionVigente(ana, liga, 1, uidLuis), isNull);
    });

    test('la sesión se recupera con el token de refresco', () async {
      String? sesion;
      final a = FirebaseRest(
          apiKey: 'prueba', projectId: 'demo-liga', emulador: emulador, alCambiarSesion: (s) => sesion = s);
      final uid = await a.entrar();
      final b = FirebaseRest(apiKey: 'prueba', projectId: 'demo-liga', emulador: emulador, sesion: sesion);
      expect(await b.entrar(), uid);
    });
  });

  test('valores de Firestore de ida y vuelta', () {
    final t = DateTime.utc(2026, 1, 2, 15);
    final liga = LigaOnline(
      codigo: 'ABC123',
      nombre: 'Amigos',
      creador: 'u1',
      miembros: const {'u1': 'Ana', '9x': 'Luis'},
      empezada: true,
      inicio: 18,
      semilla: 42,
      cierres: {18: t},
    );
    final copia = ligaDeCampos('ABC123', leerCampos({'fields': ligaAFirestore(liga)}));
    expect(copia.miembros, liga.miembros);
    expect(copia.cierres, {18: t});
    expect((copia.inicio, copia.semilla, copia.empezada), (18, 42, true));
    expect(copia.participantes, ['Ana', 'Luis']);
    expect(nombreLibre('Ana', ['Ana', 'Ana 2']), 'Ana 3');
  });
}
