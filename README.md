# Liga Fantasy

Juego para móvil de fantasy de **LaLiga**: cada jornada alineas 11
futbolistas reales sin pasarte del presupuesto y te enfrentas a otro amigo.
Gana quien sume más puntos según cómo jugaron esos futbolistas de verdad.

- 📜 Reglas completas: [docs/reglamento.md](docs/reglamento.md)
- 🌐 Ligas online con amigos o públicas, foto de la semana y cómo configurar Firebase: [docs/online.md](docs/online.md)
- 🃏 Ejemplo de carta (sin foto ni escudo oficial): [docs/carta/](docs/carta/carta_mbappe.png)

## Estado

| Parte | Estado |
|---|---|
| Reglamento | ✅ versión 0.5 (con álbum de cromos) |
| Motor de reglas (`motor/`, Dart) | ✅ puntos, alineaciones, calendario, clasificación, presupuesto |
| Datos reales de LaLiga (ESPN, gratis) | ✅ plantillas, calendario, resultados y estadísticas de la temporada actual |
| Precios de los jugadores | ✅ según los puntos de la temporada y la fuerza del equipo (fijos) |
| Liga online (Firebase gratis: ligas con código y 11 secretos hasta el cierre) | ✅ con amigos y públicas (hasta 20), foto de la semana ([detalles](docs/online.md)) |
| App en Flutter (`app/`) | ✅ varias ligas a la vez · modos: con amigos, pública, contra la máquina y prueba (temporal) · puntos en directo · web en Firebase Hosting |

## La app (`app/`)

Ábrela en VS Code con la extensión de Flutter y pulsa **F5** (ver
[app/README.md](app/README.md)). Cada vez que se sube un cambio, GitHub Actions
pasa las pruebas y genera un **APK para Android**: pestaña *Actions* → último
"Pruebas y APK" → *Artifacts* → `liga-fantasy-apk`.

## El motor (`motor/`)

Está en **Dart**, el mismo lenguaje que Flutter, para usar el mismo código en la
app (validar la alineación mientras la haces) y en el servidor (calcular la
jornada cuando acaban los partidos).

| Fichero | Qué hace |
|---|---|
| `lib/src/puntuacion.dart` | Tabla de puntos y cálculo por jugador |
| `lib/src/alineacion.dart` | Formaciones válidas y errores de una alineación |
| `lib/src/calendario.dart` | Sorteo de rivales por vueltas, secreto jornada a jornada |
| `lib/src/liga.dart` | Enfrentamientos, aplazados, clasificación y presupuesto |
| `lib/src/album.dart` | Álbum: equipos completos y presupuesto extra |
| `lib/src/espn.dart` | Descarga de ESPN: equipos, plantillas, jornadas, estadísticas, nota y precios |
| `lib/src/datos_liga.dart` | Datos de la temporada y puntos de cada jornada |
| `lib/src/online.dart` | Liga online: cliente de Firebase (REST) y servidor de prueba |
| `bin/actualizar_laliga.dart` | Actualiza `app/assets/laliga.json` con lo último de ESPN |

### Cómo probarlo

Instala el [SDK de Dart](https://dart.dev/get-dart) (o Flutter, que lo incluye) y:

```bash
cd motor
dart pub get
dart test
```

Para poner al día los datos que lleva la app (solo descarga lo nuevo):

```bash
dart run bin/actualizar_laliga.dart
```

La app también puede actualizarse sola desde la pestaña Jornada ("Actualizar
datos de LaLiga"). Los datos vienen de la API pública de ESPN: es gratis y sin
clave, pero no es oficial, así que podría cambiar sin avisar.
