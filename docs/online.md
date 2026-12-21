# Liga online con amigos

Cada uno juega en su móvil. El servidor (Firebase, gratis) solo guarda las
ligas y los 11 de cada jornada. Los puntos los calcula cada móvil con los
mismos datos de LaLiga, así que a todos les sale lo mismo.

## Cómo funciona

1. Uno **crea la liga** y le sale un código de 6 letras (por ejemplo `MFMCH2`).
2. Los demás **se unen con el código** (Bienvenida → Liga online con amigos).
3. Cuando estáis todos, quien la creó pulsa **Empezar la liga**. Empieza en la
   próxima jornada real de LaLiga y ya no se puede unir nadie más.
4. Cada uno guarda su 11 y lo puede cambiar hasta que empieza el primer partido
   de la jornada. Si no lo cambias, vale el último que guardaste.
5. Al empezar la jornada, cada móvil descarga los 11 de todos. Hasta entonces
   nadie puede ver el 11 de los demás (lo impide el servidor, no solo la app).
6. Un 11 que no cumple las normas o no cabe en el presupuesto de ese jugador
   suma 0.

## Configurar Firebase (una sola vez, unos 10 minutos)

Lo hace quien publica la app. Firebase tiene un plan gratis (Spark) que de sobra
para una liga de amigos: 50.000 lecturas y 20.000 escrituras al día.

1. Entra en <https://console.firebase.google.com> con tu cuenta de Google y
   pulsa **Crear un proyecto**. Ponle de nombre, por ejemplo, `liga-fantasy`.
   Google Analytics no hace falta.
2. **Usuarios anónimos**: menú *Compilación → Authentication → Comenzar* →
   pestaña *Método de acceso* → **Anónimo** → *Habilitar* → *Guardar*.
   (Así nadie tiene que registrarse: la app crea un usuario para cada móvil).
3. **Base de datos**: *Compilación → Firestore Database → Crear base de datos*.
   Ubicación en Europa (por ejemplo `europe-southwest1`, Madrid) y *modo de
   producción*.
4. **Reglas**: en Firestore, pestaña *Reglas*. Borra lo que hay, pega el
   contenido de [`firebase/firestore.rules`](../firebase/firestore.rules) y
   pulsa *Publicar*.
5. **Datos para la app**: icono del engranaje → *Configuración del proyecto* →
   *General*. Copia el **ID del proyecto** y la **Clave de API web**. Si no
   aparece la clave, añade una app web (botón `</>`), ponle cualquier nombre y
   copia `apiKey` y `projectId` de la configuración que te enseña.
6. Pon esos dos valores en [`app/lib/online/config.dart`](../app/lib/online/config.dart):

   ```dart
   const _apiKey = 'AIza...';
   const _projectId = 'liga-fantasy-1234';
   ```

   No son contraseñas: van dentro de la app y Google los trata como públicos. Lo
   que protege los datos son las reglas del paso 4.
7. Vuelve a ejecutar la app (F5) o descarga la APK nueva de GitHub Actions.
   En la Bienvenida, **Liga online con amigos** ya funcionará.

## Probar sin Firebase (emuladores)

Con [Firebase CLI](https://firebase.google.com/docs/cli) y Java instalados:

```bash
firebase emulators:start --only auth,firestore --project demo-liga
```

y en otra terminal, desde `app/`:

```bash
flutter run -d chrome --dart-define=FIREBASE_API_KEY=prueba --dart-define=FIREBASE_PROJECT_ID=demo-liga "--dart-define=FIREBASE_EMULADOR=127.0.0.1:9099|127.0.0.1:8080"
```

Las pruebas de las reglas están en `motor/test/firebase_test.dart` y GitHub
Actions las pasa en cada cambio.

## Limitaciones de esta primera versión

- La identidad va con el móvil (usuario anónimo). Si desinstalas la app o
  borras sus datos, entras como alguien nuevo y no puedes recuperar tu sitio
  en la liga. Más adelante se puede añadir entrar con Google.
- La hora de cierre de cada jornada se fija al empezar la liga. Si LaLiga
  cambia el horario del primer partido de una jornada, el cierre no se mueve.
- Quien crea la liga podría tocar los datos de la liga a mano desde la consola
  de Firebase (es una liga entre amigos: se confía en él).
