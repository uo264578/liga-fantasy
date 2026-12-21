# Liga Fantasy

Juego para móvil de fantasy de **LaLiga** entre amigos: cada jornada alineas 11
futbolistas reales sin pasarte del presupuesto y te enfrentas a otro amigo.
Gana quien sume más puntos según cómo jugaron esos futbolistas de verdad.

- 📜 Reglas completas: [docs/reglamento.md](docs/reglamento.md)
- 🃏 Ejemplo de carta (sin foto ni escudo oficial): [docs/carta/](docs/carta/carta_mbappe.png)

## Estado

| Parte | Estado |
|---|---|
| Reglamento | ✅ versión 0.2 (con álbum de cromos) |
| Motor de reglas (`motor/`, Dart) | ✅ puntos, alineaciones, calendario, clasificación, presupuesto |
| Prueba de datos con API-Football | ✅ con datos de ejemplo · ⏳ falta probar con una clave real |
| Precios de los jugadores | ⏳ |
| Servidor (cuentas, ligas, cálculo automático cada jornada) | ⏳ |
| App en Flutter (`app/`) | ✅ primera versión jugable con jornadas simuladas · ⏳ datos reales y amigos de verdad |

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
| `lib/src/api_football.dart` | Convierte las respuestas de API-Football |
| `bin/prueba_jornada.dart` | Prueba de datos: puntos de una jornada real |

### Cómo probarlo

Instala el [SDK de Dart](https://dart.dev/get-dart) (o Flutter, que lo incluye) y:

```bash
cd motor
dart pub get
dart test
dart run bin/prueba_jornada.dart --ejemplo
```

Con una jornada real (necesitas una clave gratuita de
[API-Football](https://www.api-football.com/), unas 21 peticiones por jornada):

```bash
APISPORTS_KEY=tu_clave dart run bin/prueba_jornada.dart --temporada 2024 --jornada 10
```

El plan gratuito de API-Football puede no incluir la temporada actual; para la
prueba vale una pasada.
