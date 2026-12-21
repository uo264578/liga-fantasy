import 'dart:math';

import 'package:motor/motor.dart';

import '../datos/jugadores.dart';

/// Alineación aleatoria válida que cabe en [presupuesto]. La usan los amigos
/// de prueba y el botón "Autocompletar".
List<Jugador> alineacionAleatoria(int presupuesto, Random azar,
    {Formacion? formacion, List<Jugador> fijos = const []}) {
  final f = formacion ?? formacionesValidas[azar.nextInt(formacionesValidas.length)];
  final huecos = <Posicion>[
    Posicion.portero,
    for (var i = 0; i < f.defensas; i++) Posicion.defensa,
    for (var i = 0; i < f.medios; i++) Posicion.medio,
    for (var i = 0; i < f.delanteros; i++) Posicion.delantero,
  ];
  final elegidos = <Jugador>[];
  for (final j in fijos) {
    if (huecos.remove(j.posicion)) elegidos.add(j);
  }
  huecos.shuffle(azar);

  // Lo mínimo que costarían los huecos que quedan con los más baratos que
  // aún no se han elegido (para no quedarse sin dinero a mitad).
  int reservaPara(Iterable<Posicion> resto) {
    var total = 0;
    for (final p in Posicion.values) {
      final n = resto.where((x) => x == p).length;
      if (n == 0) continue;
      final precios = catalogo
          .where((j) => j.posicion == p && !elegidos.any((e) => e.id == j.id))
          .map((j) => j.precio)
          .toList()
        ..sort();
      total += precios.take(n).fold(0, (s, x) => s + x);
    }
    return total;
  }

  var queda = presupuesto - costeAlineacion(elegidos);
  for (var i = 0; i < huecos.length; i++) {
    final reserva = reservaPara(huecos.skip(i + 1));
    final disponible = queda - reserva;
    final candidatos = catalogo
        .where((j) => j.posicion == huecos[i] && j.precio <= disponible && !elegidos.any((e) => e.id == j.id))
        .toList();
    if (candidatos.isEmpty) break;
    // Intenta gastar el presupuesto repartido entre los huecos que quedan,
    // con algo de azar para que no salga siempre lo mismo.
    final objetivo = (queda / (huecos.length - i)) * (0.6 + azar.nextDouble() * 0.9);
    candidatos.sort((a, b) => (a.precio - objetivo).abs().compareTo((b.precio - objetivo).abs()));
    final indice = azar.nextInt(min(6, candidatos.length));
    final elegido = candidatos[indice];
    elegidos.add(elegido);
    queda -= elegido.precio;
  }
  return elegidos;
}
