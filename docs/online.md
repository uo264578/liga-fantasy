# Ligas online: con amigos, públicas y foto de la semana

Cada uno juega en su móvil. El servidor (Firebase, gratis) solo guarda las
ligas y los 11 de cada jornada. Los puntos los calcula cada móvil con los
mismos datos de LaLiga, así que a todos les sale lo mismo.

## Cómo funciona

0. Cada uno **crea su cuenta** con correo y contraseña (Liga con amigos o Liga
   pública → Crea tu cuenta). Con ella, desde otro móvil o navegador, *Ya tengo
   cuenta* recupera todas tus ligas online con lo jugado y el 11 guardado. Si olvidas la
   contraseña, *He olvidado la contraseña* manda un correo para cambiarla.
1. Uno **crea la liga** y le sale un código de 6 letras (por ejemplo `MFMCH2`).
2. Los demás **se unen con el código** (Inicio → Liga con amigos).
3. Cuando estáis todos, quien la creó pulsa **Empezar la liga**. Empieza en la
   próxima jornada real de LaLiga y ya no se puede unir nadie más.
4. Cada uno guarda su 11 y lo puede cambiar hasta que empieza el primer partido
   de la jornada. Si no lo cambias, vale el último que guardaste.
5. Al empezar la jornada, cada móvil descarga los 11 de todos. Hasta entonces
   nadie puede ver el 11 de los demás (lo impide el servidor, no solo la app).
6. Un 11 que no cumple las normas o no cabe en el presupuesto de ese jugador
   suma 0.
7. Mientras la app está abierta, se actualiza sola: cada 2 minutos si hay
   partidos jugándose y cada hora si no. Durante un partido se ven los puntos
   **provisionales** (con borde rojo) y el marcador del duelo va con ellos; al
   terminar el partido pasan a definitivos. Al acabar la jornada real se pasa
   sola a la siguiente.

### Liga pública

*Inicio → Liga pública → Buscar liga* te mete en una liga de como mucho 20 que
empieza en la próxima jornada real: la más llena que tenga sitio o, si no hay,
una nueva. No hay sala de espera: puede entrar gente hasta el cierre de esa
jornada (el servidor no deja entrar después ni pasar de 20), así que hasta
entonces el rival es provisional. Con impares, cada jornada descansa uno.

### Foto de la semana

Pestaña **Fotos** de cada liga online. Cada uno sube hasta 2 imágenes por
jornada (la app las reduce a 1080 px en JPEG; el servidor admite hasta 750 KB)
y vota una de los demás. La semana va del cierre de una jornada al de la
siguiente; al acabar, la más votada sale en el inicio y en la pestaña Jornada.
Las imágenes se guardan en Firestore (Cloud Storage necesitaría el plan Blaze).
Las reglas impiden subir fuera de plazo, más de 2, votar la tuya, votar en otra
jornada o borrar fotos de otros. Denunciar oculta la foto para quien denuncia y,
con suficientes denuncias, para todos.

Se juega desde la **APK de Android**, la **app de Windows** o el **navegador**
(móvil u ordenador, también iPhone): todos en la misma liga.

## Configurar Firebase (una sola vez, unos 10 minutos)

Lo hace quien publica la app. Firebase tiene un plan gratis (Spark) que de sobra
para una liga de amigos: 50.000 lecturas y 20.000 escrituras al día.

1. Entra en <https://console.firebase.google.com> con tu cuenta de Google y
   pulsa **Crear un proyecto**. Ponle de nombre, por ejemplo, `liga-fantasy`.
   Google Analytics no hace falta.
2. **Usuarios**: menú *Compilación → Authentication → Comenzar* → pestaña
   *Método de acceso*: activa **Correo electrónico/contraseña** y también
   **Anónimo** (lo usan quienes entraron antes de que hubiera cuentas).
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

## Publicar la web (Firebase Hosting, gratis)

Así tus amigos juegan con un enlace, sin instalar nada:
`https://ligafantasy1vs1.web.app`. En el móvil pueden usar *Añadir a pantalla de
inicio* y se abre como una app. GitHub Actions la publica sola en cada cambio
(y también las reglas de Firestore). Hay que darle permiso una vez:

1. En <https://console.cloud.google.com/iam-admin/serviceaccounts> elige tu
   proyecto de Firebase → **Crear cuenta de servicio**. Nombre: `github`.
   Rol: **Administrador de Firebase** → *Listo*.
2. Pulsa la cuenta creada → pestaña *Claves* → *Agregar clave → Crear clave
   nueva → JSON*. Se descarga un archivo `.json`. **Este sí es secreto**: no
   lo subas al repositorio ni lo pegues en ningún chat.
3. En GitHub, en el repositorio: *Settings → Secrets and variables → Actions*
   → **New repository secret**: nombre `FIREBASE_SERVICE_ACCOUNT`, valor: todo
   el contenido del `.json`. (El ID del proyecto ya está en `.firebaserc`.)
4. En *Actions*, vuelve a ejecutar el último “Pruebas, APK y web” (o sube
   cualquier cambio). Cuando termine el paso *web*, la tienes en
   `https://ligafantasy1vs1.web.app`. Después de esto ya puedes borrar el `.json`
   de tu ordenador.

Si prefieres hacerlo a mano con [Firebase CLI](https://firebase.google.com/docs/cli),
desde la carpeta del repositorio:

```bash
cd app && flutter build web --release --no-web-resources-cdn && cd ..
firebase deploy --only hosting,firestore:rules --project TU-PROYECTO
```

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

- Los puntos se actualizan solos solo con la app abierta (o al volver a
  ella). Avisar con notificaciones con la app cerrada necesitaría un servidor
  que trabaje solo (en Firebase, el plan Blaze).
- Los puntos en directo son provisionales: la nota y la portería a cero se
  cierran cuando termina el partido.

- La hora de cierre de cada jornada se fija al empezar la liga. Si LaLiga
  cambia el horario del primer partido de una jornada, el cierre no se mueve.
- Quien crea la liga podría tocar los datos de la liga a mano desde la consola
  de Firebase (es una liga entre amigos: se confía en él).
