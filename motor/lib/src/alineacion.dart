import 'jugador.dart';
import 'posicion.dart';

class Formacion {
  const Formacion(this.defensas, this.medios, this.delanteros);
  final int defensas;
  final int medios;
  final int delanteros;

  String get nombre => '$defensas-$medios-$delanteros';

  @override
  String toString() => nombre;
}

/// Límites de cada línea (además del portero, que siempre es uno).
const minDefensas = 3, maxDefensas = 5;
const minMedios = 3, maxMedios = 5;
const minDelanteros = 1, maxDelanteros = 3;
const jugadoresPorAlineacion = 11;

/// 3-4-3, 3-5-2, 4-3-3, 4-4-2, 4-5-1, 5-3-2 y 5-4-1.
final List<Formacion> formacionesValidas = [
  for (var d = minDefensas; d <= maxDefensas; d++)
    for (var m = minMedios; m <= maxMedios; m++)
      for (var f = minDelanteros; f <= maxDelanteros; f++)
        if (d + m + f == jugadoresPorAlineacion - 1) Formacion(d, m, f),
];

int costeAlineacion(Iterable<Jugador> jugadores) =>
    jugadores.fold(0, (suma, j) => suma + j.precio);

/// La formación que forman estos jugadores, o null si no es una válida.
Formacion? formacionDe(List<Jugador> jugadores) {
  int contar(Posicion p) => jugadores.where((j) => j.posicion == p).length;
  if (jugadores.length != jugadoresPorAlineacion) return null;
  if (contar(Posicion.portero) != 1) return null;
  final d = contar(Posicion.defensa);
  final m = contar(Posicion.medio);
  final f = contar(Posicion.delantero);
  for (final formacion in formacionesValidas) {
    if (formacion.defensas == d && formacion.medios == m && formacion.delanteros == f) {
      return formacion;
    }
  }
  return null;
}

/// Lista de problemas de una alineación (vacía si se puede guardar).
List<String> erroresAlineacion(List<Jugador> jugadores, int presupuesto) {
  final errores = <String>[];
  int contar(Posicion p) => jugadores.where((j) => j.posicion == p).length;

  if (jugadores.length != jugadoresPorAlineacion) {
    errores.add('Tienes ${jugadores.length} jugadores y tienen que ser $jugadoresPorAlineacion.');
  }
  if (jugadores.map((j) => j.id).toSet().length != jugadores.length) {
    errores.add('Hay un jugador repetido en tu alineación.');
  }
  final porteros = contar(Posicion.portero);
  if (porteros != 1) errores.add('Tiene que haber 1 portero (tienes $porteros).');

  void rango(Posicion p, int min, int max, String plural) {
    final n = contar(p);
    if (n < min || n > max) errores.add('Tiene que haber de $min a $max $plural (tienes $n).');
  }

  rango(Posicion.defensa, minDefensas, maxDefensas, 'defensas');
  rango(Posicion.medio, minMedios, maxMedios, 'centrocampistas');
  rango(Posicion.delantero, minDelanteros, maxDelanteros, 'delanteros');

  final coste = costeAlineacion(jugadores);
  if (coste > presupuesto) {
    errores.add('Te pasas del presupuesto: cuesta $coste M y tienes $presupuesto M.');
  }
  return errores;
}
