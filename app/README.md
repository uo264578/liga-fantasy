# App Liga Fantasy (Flutter)

Primera versión jugable **sin servidor**: una liga de prueba contigo y 9 amigos
simulados. Las jornadas de LaLiga son **simuladas** hasta que se conecten los
datos reales; los puntos se calculan con las reglas del motor (`../motor`).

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

- **Alineación**: eliges formación y tocas cada hueco para elegir jugador sin
  pasarte del presupuesto. "Rellenar" completa los huecos vacíos.
- **Jornada**: tu rival, el resultado y los puntos de cada jugador (toca uno
  para ver su carta y el desglose).
- **Álbum**: los cromos de cada equipo; se desbloquean al alinear a los
  jugadores. 15 de un equipo: +10 M; todos los equipos: +50 M.
- **Clasificación**: puntos, desempate y presupuesto de cada uno.

Los jugadores de `lib/datos/jugadores.dart` son de prueba (LaLiga 2025-26, puede
que no estén al día) y los precios son inventados.
