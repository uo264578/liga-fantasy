import 'dart:math';

class Emparejamiento {
  const Emparejamiento(this.local, this.visitante);
  final String local;
  final String visitante;

  bool incluye(String participante) => local == participante || visitante == participante;

  String? rivalDe(String participante) {
    if (participante == local) return visitante;
    if (participante == visitante) return local;
    return null;
  }

  @override
  String toString() => '$local vs $visitante';
}

class JornadaFantasy {
  const JornadaFantasy(this.numero, this.emparejamientos, {this.descansa});
  final int numero;
  final List<Emparejamiento> emparejamientos;

  /// Si la liga tiene un número impar de amigos, cada jornada descansa uno.
  final String? descansa;
}

/// Calendario por vueltas: en cada vuelta todos se enfrentan una vez con todos,
/// pero el orden se sortea. El servidor guarda la [semilla] en secreto y solo
/// enseña una jornada cuando ha terminado la anterior, así nadie sabe quién
/// será su próximo rival.
class Calendario {
  Calendario(List<String> participantes, this.semilla)
      : participantes = List.unmodifiable(participantes) {
    if (participantes.length < 2) {
      throw ArgumentError('Hacen falta al menos 2 participantes.');
    }
    if (participantes.toSet().length != participantes.length) {
      throw ArgumentError('Hay participantes repetidos.');
    }
  }

  final List<String> participantes;
  final int semilla;

  int get jornadasPorVuelta =>
      participantes.length.isEven ? participantes.length - 1 : participantes.length;

  /// Jornada número [numero] (empieza en 1). Siempre da lo mismo para la
  /// misma semilla, y no hay límite de vueltas.
  JornadaFantasy jornada(int numero) {
    if (numero < 1) throw ArgumentError('Las jornadas empiezan en 1.');
    final vuelta = (numero - 1) ~/ jornadasPorVuelta;
    final ronda = (numero - 1) % jornadasPorVuelta;
    final jornadas = _sortearVuelta(vuelta);
    final j = jornadas[ronda];
    return JornadaFantasy(numero, j.emparejamientos, descansa: j.descansa);
  }

  List<JornadaFantasy> _sortearVuelta(int vuelta) {
    final azar = Random(semilla * 1000003 + vuelta);
    // Método del círculo: uno fijo y el resto va rotando.
    final lista = <String?>[...participantes]..shuffle(azar);
    if (lista.length.isOdd) lista.add(null); // null = descansa
    final n = lista.length;
    final rondas = <JornadaFantasy>[];
    for (var r = 0; r < n - 1; r++) {
      final emparejamientos = <Emparejamiento>[];
      String? descansa;
      for (var i = 0; i < n ~/ 2; i++) {
        final a = lista[i];
        final b = lista[n - 1 - i];
        if (a == null || b == null) {
          descansa = a ?? b;
          continue;
        }
        // Alternar quién es "local" para que quede repartido.
        emparejamientos.add((r + i).isEven ? Emparejamiento(a, b) : Emparejamiento(b, a));
      }
      rondas.add(JornadaFantasy(r + 1, emparejamientos, descansa: descansa));
      lista.insert(1, lista.removeLast());
    }
    rondas.shuffle(azar);
    return rondas;
  }
}
