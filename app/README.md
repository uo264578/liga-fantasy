# App Liga Fantasy (Flutter)

Versión jugable **sin servidor**: una liga contigo y 9 amigos de prueba (eligen
su 11 al azar). Los jugadores, partidos y estadísticas son **reales** (LaLiga de
la temporada actual, desde ESPN) y los puntos se calculan con las reglas del
motor (`../motor`). Al empezar eliges jugar **en directo** o **repetir la
temporada** desde la jornada 1.

## Ejecutar

Desde VS Code con la extensión de Flutter: abre la carpeta `app`, elige el
dispositivo abajo a la derecha (Chrome, Windows o tu móvil) y pulsa **F5**.

O desde la terminal:

```bash
cd app
flutter pub get
flutter run
```

## Pantallas

- **Bienvenida**: liga online con amigos (crear o unirse con código; ver
  [docs/online.md](../docs/online.md)) o jugar solo contra amigos de prueba.
- **Alineación**: eliges formación y tocas cada hueco para elegir jugador sin
  pasarte del presupuesto. "Rellenar" completa los huecos vacíos y "Guardar 11"
  lo guarda (se puede cambiar hasta que empiece la jornada).
- **Jornada**: tu rival, el resultado, los puntos de cada jugador (toca uno
  para ver su carta y el desglose) y los partidos reales de la jornada.
- **Álbum**: los cromos de cada equipo; se desbloquean cuando empieza la
  jornada con ellos en tu 11. 15 de un equipo: +5 M; todos los equipos: +30 M.
- **Clasificación**: puntos, desempate y presupuesto de cada uno.
- **Normas**: todas las reglas, con la tabla de puntuación.
- **Resultados anteriores** (desde Jornada): cada jornada jugada con todos los
  enfrentamientos, los 11 que puso cada uno y los puntos de cada jugador.

Los datos vienen en `assets/laliga.json` y se pueden actualizar desde la propia
app (pestaña Jornada → "Actualizar datos de LaLiga") o con
`dart run bin/actualizar_laliga.dart` desde `motor/`.
