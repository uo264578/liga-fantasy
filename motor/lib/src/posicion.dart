enum Posicion {
  portero('POR', 'Portero'),
  defensa('DEF', 'Defensa'),
  medio('MED', 'Centrocampista'),
  delantero('DEL', 'Delantero');

  const Posicion(this.abreviatura, this.nombre);

  final String abreviatura;
  final String nombre;

  /// Las fuentes usan "G", "D", "M", "F" y también
  /// "Goalkeeper", "Defender", "Midfielder", "Attacker" en las plantillas.
  static Posicion? desdeApi(String? codigo) {
    switch (codigo?.trim().toUpperCase()) {
      case 'G':
      case 'GOALKEEPER':
        return Posicion.portero;
      case 'D':
      case 'DEFENDER':
        return Posicion.defensa;
      case 'M':
      case 'MIDFIELDER':
        return Posicion.medio;
      case 'F':
      case 'ATTACKER':
        return Posicion.delantero;
    }
    return null;
  }
}
