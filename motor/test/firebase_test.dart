// Prueba el cliente de Firebase y las reglas (firebase/firestore.rules)
// contra los emuladores. Solo se ejecuta si está la variable
// FIREBASE_EMULADOR, por ejemplo:
//
//   firebase emulators:exec --only auth,firestore --project demo-liga \
//     "cd motor && FIREBASE_EMULADOR='127.0.0.1:9099|127.0.0.1:8080' dart test test/firebase_test.dart"
import 'dart:io';
import 'dart:typed_data';

import 'package:motor/motor.dart';
import 'package:test/test.dart';

void main() {
  final emulador = Platform.environment['FIREBASE_EMULADOR'];

  FirebaseRest nuevo() => FirebaseRest(apiKey: 'prueba', projectId: 'demo-liga', emulador: emulador);

  group('Firebase (emulador)', skip: emulador == null ? 'sin FIREBASE_EMULADOR' : null, () {
    test('ligas públicas: hasta 20 y solo antes de su primera jornada', () async {
      final inicio = 30 + DateTime.now().microsecond % 8; // para no chocar con otras pruebas
      final cierres = {
        for (var j = inicio; j <= 38; j++) j: DateTime.now().toUtc().add(Duration(seconds: j == inicio ? 25 : 3600 * j)),
      };
      final primero = nuevo();
      final a = await primero.unirseAPublica('Ana', inicio: inicio, semilla: 3, cierres: cierres);
      expect(a.publica, isTrue);
      expect(a.jugando, isTrue);
      // Otros 19 entran en la misma; el 21 ya va a otra.
      for (var i = 2; i <= 20; i++) {
        final l = await nuevo().unirseAPublica('Ana', inicio: inicio, semilla: 9, cierres: cierres);
        expect(l.codigo, a.codigo, reason: 'jugador $i');
      }
      final llena = (await primero.leerLiga(a.codigo))!;
      expect(llena.miembros, hasLength(20));
      expect(llena.miembros.values.toSet(), hasLength(20), reason: 'nombres sin repetir');
      final otra = await nuevo().unirseAPublica('Luis', inicio: inicio, semilla: 9, cierres: cierres);
      expect(otra.codigo, isNot(a.codigo));
      // Saltarse el límite a mano tampoco se puede.
      await expectLater(nuevo().unirse(a.codigo, 'Pepe'), throwsA(isA<ErrorServidor>()));
      // Nadie la puede "empezar" ni cambiar.
      await expectLater(primero.empezarLiga(otra.codigo, inicio: 1, semilla: 1, cierres: cierres),
          throwsA(isA<ErrorServidor>()));
      // Se puede guardar el 11 sin que nadie la empiece.
      await primero.guardarAlineacion(a, inicio, [1, 2, 3]);
      // Cuando empieza su primera jornada ya no entra nadie.
      final tarde = nuevo();
      await tarde.entrar();
      final espera = cierres[inicio]!.difference(DateTime.now()) + const Duration(seconds: 1);
      if (!espera.isNegative) await Future<void>.delayed(espera);
      await expectLater(tarde.unirse(otra.codigo, 'Tarde'), throwsA(isA<ErrorServidor>()));
      final nueva = await tarde.unirseAPublica('Tarde', inicio: inicio, semilla: 1, cierres: cierres);
      expect(nueva.codigo, isNot(otra.codigo));
    });

    test('foto de la semana: subir, votar, denunciar y cerrar la votación', () async {
      final ana = nuevo(), luis = nuevo(), intruso = nuevo();
      final uidAna = await ana.entrar();
      final uidLuis = await luis.entrar();
      await intruso.entrar();
      final creada = await ana.crearLiga(nombreLiga: 'Memes', miNombre: 'Ana');
      await luis.unirse(creada.codigo, 'Luis');
      final ahora = DateTime.now().toUtc();
      final liga = await ana.empezarLiga(creada.codigo, inicio: 1, semilla: 1, cierres: {
        1: ahora.subtract(const Duration(days: 1)),
        2: ahora.add(const Duration(seconds: 6)),
      });
      expect(liga.semanaEn(DateTime.now()), 1);
      final img = Uint8List.fromList(List.generate(2000, (i) => i % 256));
      await ana.subirFoto(liga, 1, img);
      await ana.subirFoto(liga, 1, img);
      await expectLater(ana.subirFoto(liga, 1, img), throwsA(predicate((e) => '$e'.contains('Ya has subido'))));
      await luis.subirFoto(liga, 1, Uint8List.fromList([1, 2, 3]));
      await expectLater(intruso.subirFoto(liga, 1, img), throwsA(isA<ErrorServidor>()));
      await expectLater(intruso.leerSemana(liga.codigo, 1), throwsA(isA<ErrorServidor>()));

      var semana = await luis.leerSemana(liga.codigo, 1);
      expect(semana.fotos, hasLength(3));
      final deAna = semana.fotos.where((f) => f.uid == uidAna).toList();
      expect(deAna.first.imagen, img);
      expect(deAna.first.fecha.difference(DateTime.now()).inMinutes.abs(), lessThan(5));
      final deLuis = semana.fotos.firstWhere((f) => f.uid == uidLuis);

      // Votar: la tuya no; se puede cambiar el voto.
      await expectLater(ana.votar(liga, 1, deAna.first.id), throwsA(isA<ErrorServidor>()));
      await ana.votar(liga, 1, deLuis.id);
      await luis.votar(liga, 1, deAna.first.id);
      await luis.votar(liga, 1, deAna.last.id);
      semana = await ana.leerSemana(liga.codigo, 1);
      expect(semana.votos, {uidAna: deLuis.id, uidLuis: deAna.last.id});
      // Empate a 1: gana la que se subió antes (la de Ana).
      expect(semana.ganadora(2)!.id, deAna.last.id);

      // Con 2 en la liga, una denuncia la oculta.
      await ana.denunciar(liga, 1, deLuis.id);
      semana = await luis.leerSemana(liga.codigo, 1);
      expect(semana.oculta(deLuis.id, 2), isTrue);
      expect(semana.ganadora(2)!.id, deAna.last.id);

      // Borrar: solo las tuyas.
      await expectLater(luis.borrarFoto(liga.codigo, deAna.first.id), throwsA(isA<ErrorServidor>()));
      await ana.borrarFoto(liga.codigo, deAna.first.id);

      // Acabada la semana ya no se vota ni se sube.
      await Future<void>.delayed(const Duration(seconds: 7));
      await expectLater(ana.votar(liga, 1, deAna.last.id), throwsA(isA<ErrorServidor>()));
      await expectLater(luis.subirFoto(liga, 1, img), throwsA(isA<ErrorServidor>()));
      expect(liga.semanaEn(DateTime.now()), 2);
    });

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
      await movil.guardarMisLigas([liga.codigo]);

      // La sesión guardada en el móvil recuerda el correo.
      final reabierta = FirebaseRest(apiKey: 'prueba', projectId: 'demo-liga', emulador: emulador, sesion: sesionGuardada);
      expect(reabierta.correo, correo);
      expect(await reabierta.entrar(), sinCorreo);

      // Otro móvil: contraseña mala, y luego la buena.
      final otro = nuevo();
      await expectLater(otro.iniciarSesion(correo, 'mala123'),
          throwsA(predicate((e) => '$e' == 'Correo o contraseña incorrectos.')));
      expect(await otro.iniciarSesion(correo.toUpperCase(), 'secreta1'), sinCorreo);
      expect(await otro.leerMisLigas(), [liga.codigo]);

      // Nadie más puede usar ese correo ni ve tu liga.
      final pepe = nuevo();
      await expectLater(pepe.registrarse(correo, 'otra123'), throwsA(predicate((e) => '$e'.contains('Ya hay una cuenta'))));
      await expectLater(pepe.registrarse('pepe@ejemplo.com', '123'), throwsA(predicate((e) => '$e'.contains('6 caracteres'))));
      expect(await pepe.leerMisLigas(), isEmpty);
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
