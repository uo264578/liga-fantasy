# Reglamento de Liga Fantasy

> Versión 0.5. Todo lo que tiene un número (presupuesto, puntos…) se puede ajustar.

## 1. La idea

Una liga privada entre amigos (unos 10) basada en **LaLiga EA Sports** (primera
división de España). Cada jornada real juegas un "partido" contra otro amigo:
cada uno alinea 11 futbolistas reales y gana quien sume más puntos según cómo
jueguen esos futbolistas en sus partidos de verdad.

## 2. La alineación

- Cada jornada eliges **un 11 nuevo**, sin mercado ni plantilla: puedes poner a
  quien quieras siempre que no te pases del presupuesto.
- **Sin suplentes.** Si un jugador no juega, suma 0.
- **Se pueden repetir jugadores entre amigos.** Tú y tu rival podéis llevar a
  Mbappé a la vez; dentro de tu 11, cada jugador solo una vez.
- Solo se pueden alinear jugadores de la **primera plantilla**: dorsales del
  1 al 25 (los del filial llevan del 26 en adelante) o cualquiera que ya haya
  jugado en Liga esta temporada.
- Tu 11 se **guarda** y lo puedes cambiar y volver a guardar las veces que
  quieras **hasta que empieza el primer partido** de la jornada. Entonces se
  juega el último 11 guardado (y sigue guardado para la jornada siguiente).
  Si nunca guardaste un 11, sumas 0.
- En la repetición de la temporada, la jornada empieza al pulsar "Jugar jornada".
- Se puede jugar **en directo** (empezando en la próxima jornada real) o
  **repetir la temporada** desde la jornada 1 con los partidos ya jugados.

### Formaciones

Siempre 1 portero, y además:

| Línea | Mínimo | Máximo |
|---|---|---|
| Defensas | 3 | 5 |
| Centrocampistas | 3 | 5 |
| Delanteros | 1 | 3 |

Eso da 7 formaciones: **3-4-3, 3-5-2, 4-3-3, 4-4-2, 4-5-1, 5-3-2 y 5-4-1**.

## 3. Presupuesto y precios

- Todos empiezan con **100 millones**.
- Por cada **punto de liga** conseguido (ver el apartado 5) se gana **1 millón**
  más para las jornadas siguientes (una victoria: +3 M).
- Presupuesto de una jornada = 100 M + puntos de liga acumulados × 1 M + extra
  del álbum (apartado 7).
- **Precios fijos.** Se calculan una vez con los puntos que lleva cada jugador
  en la temporada **y lo bueno que es su equipo** (puntos por partido en la
  Liga): valor = puntos × (0,3 + 1,4 × fuerza del equipo), donde la fuerza va
  de 0 (el peor equipo) a 1 (el mejor). Con los mismos puntos, uno del líder
  vale unas 5-6 veces más que uno del colista.
- El de más valor cuesta 100 M y quien no ha jugado, 3 M. La curva deja muy
  pocos jugadores caros y muchos baratos (ahora: 4 de 50 M o más, 16 de 25 M o
  más y la mitad a 4 M o menos), así que hay que combinar una o dos
  estrellas con jugadores de equipos más flojos (con 100 M, una sola estrella
  ya se lleva casi todo).
- Los jugadores que lleguen después (fichajes) reciben su precio al aparecer.

## 4. Puntos de cada futbolista

Se calculan con las estadísticas reales del partido (fuente: la API pública de
ESPN, gratuita).

| Concepto | POR | DEF | MED | DEL |
|---|---|---|---|---|
| Jugar menos de 60 min | +1 | +1 | +1 | +1 |
| Jugar 60 min o más | +2 | +2 | +2 | +2 |
| Gol | +10 | +6 | +5 | +4 |
| Asistencia | +3 | +3 | +3 | +3 |
| Portería a cero (jugando 60 min o más) | +4 | +3 | +1 | 0 |
| Cada 2 goles encajados por su equipo | −1 | −1 | – | – |
| Cada 3 paradas | +1 | – | – | – |
| Penalti parado | +5 | +5 | +5 | +5 |
| Penalti fallado | −2 | −2 | −2 | −2 |
| Penalti cometido | −1 | −1 | −1 | −1 |
| Gol en propia puerta | −2 | −2 | −2 | −2 |
| Amarilla | −1 | −1 | −1 | −1 |
| Roja (la doble amarilla cuenta la primera amarilla y la roja) | −3 | −3 | −3 | −3 |

Además, según la **nota del partido** (3 a 10). Como la fuente gratuita no da
notas, **la calcula el juego** con las estadísticas: parte de 6 y suma o resta
por goles, asistencias, tiros a puerta, paradas, portería a cero o goles
encajados, tarjetas, goles en propia, penaltis, faltas, fueras de juego y si su
equipo ganó o perdió. Quien juega menos de 30 minutos se queda cerca del 6.

| Nota | Puntos |
|---|---|
| 8,5 o más | +4 |
| 8,0 – 8,4 | +3 |
| 7,5 – 7,9 | +2 |
| 7,0 – 7,4 | +1 |
| 6,0 – 6,9 | 0 |
| 5,0 – 5,9 | −1 |
| menos de 5 | −2 |

Si el jugador no juega ni un minuto: **0 puntos**, sin nada más.

## 5. Enfrentamientos y clasificación

- Cada jornada hay enfrentamientos de uno contra uno (con 10 amigos, 5 por jornada).
- Gana quien sume más puntos con su 11:
  **victoria 3 puntos, empate 1 a cada uno, derrota 0**.
- La clasificación se ordena por puntos de liga; si hay empate, por puntos
  fantasy a favor.

### Calendario

- Se juegan **varias vueltas**. En cada vuelta todos se enfrentan una vez con
  todos (con 10 amigos, 9 jornadas por vuelta, así que una temporada de LaLiga
  da para unas 4 vueltas).
- El orden se sortea y **no se sabe quién es el siguiente rival hasta que acaba
  la jornada anterior**.
- Si sois un número impar, cada jornada descansa uno (no suma ni pierde puntos).

### Partidos aplazados

- La jornada es la de LaLiga (de la 1 a la 38). Un partido aplazado sigue
  perteneciendo a su jornada aunque se juegue semanas después.
- Si se aplaza un partido real, los jugadores de esos equipos quedan **pendientes**.
- Los enfrentamientos en los que alguien lleve a uno de esos jugadores no se
  cierran **hasta que se juegue el partido**. Entonces se suman los puntos de
  liga y los millones.
- La liga sigue con normalidad mientras tanto.

## 6. Las cartas

Cada futbolista se muestra como una carta (ejemplo en `docs/carta/`):

- Nombre, equipo, dorsal, posición, precio, las siglas del equipo debajo del
  escudo y los puntos que lleva en la temporada debajo de la posición.
- **Sin fotos reales ni escudos oficiales** (tienen derechos de autor y de
  imagen): un avatar dibujado genérico y un escudo inventado con los colores y
  las siglas del club. El avatar no lleva tonos de piel (no tenemos datos del
  aspecto de cada jugador): la cara va en los colores de la carta.
- El color del borde según el precio (bronce, plata, oro y especial).

## 7. Álbum de cromos

- Cada equipo de LaLiga tiene su página en el álbum con todos sus jugadores.
- Cuando **empieza** una jornada, **los 11 jugadores de tu 11 guardado se
  desbloquean** en tu álbum (si ya los tenías, no pasa nada). Guardar el 11 no
  da cromos.
- Con **15 cromos de un equipo** ese equipo queda completo y ganas **+5 M** de
  presupuesto en todas las jornadas siguientes. Si un equipo tiene menos de 15
  jugadores en el juego, hay que tenerlos todos.
- Si completas **todos los equipos**: **+30 M** más.
- Así compensa ir variando de jugadores en vez de poner siempre los mismos.

## 8. Modos y ligas online

Se pueden jugar varias ligas a la vez (cada una con su presupuesto, álbum y 11).

- **Liga con amigos:** se crea una liga y los amigos se unen con su código de 6
  letras. Al empezarla ya no entra nadie más y empieza en la próxima jornada real.
- **Liga pública:** contra desconocidos, como mucho **20 equipos**. Te mete en
  una liga que empieza en la próxima jornada real (la más llena que tenga
  sitio, o una nueva). Se puede entrar hasta que empieza esa jornada, así que el
  rival de la primera jornada no es fijo hasta entonces. Si sois impares, cada
  jornada descansa uno.
- **Contra la máquina:** tú contra 9 rivales que eligen su 11 al azar, en directo.
- **Modo prueba** (temporal): desde la jornada 1 con los partidos ya jugados.
- En las ligas online nadie puede ver el 11 de los demás hasta que empieza la jornada.
- El cierre de una jornada es su primer partido, sin contar los adelantados
  semanas antes (por ejemplo por la Supercopa); esos cuentan igual.
- Más detalles y cómo configurarlas: [online.md](online.md).

### Foto de la semana

- En las ligas online cada uno sube hasta **2 fotos o memes** por jornada y vota
  su favorita de los demás (un voto, que se puede cambiar).
- Se vota hasta que empieza la siguiente jornada. La más votada (con al menos un
  voto) sale en el inicio y arriba de la pestaña Jornada la semana siguiente.
  Empate: gana la que se subió antes.
- Denunciar una foto la oculta para ti; con la mitad de la liga denunciándola
  (como mucho 3 denuncias) se oculta para todos.

## 9. Pendiente de decidir

- Si habrá capitán (puntos dobles).
- Cuántas vueltas exactas y qué pasa al acabar la temporada.
