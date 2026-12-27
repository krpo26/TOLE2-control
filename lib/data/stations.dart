/// Estaciones de servicio de la red Combustible Edenred en Tucumán.
class Station {
  final String brand; // '' = estación sin marca indicada (red Edenred)
  final String address;
  final String department;

  const Station(this.brand, this.address, this.department);

  /// Marca para mostrar.
  String get brandLabel => brand.isEmpty ? 'Estación Edenred' : brand;

  /// Texto que se manda a Google Maps: con la marca y la localidad
  /// para que encuentre la estación.
  String get mapsQuery {
    final place = kDepartmentPlace[department] ?? department;
    final b = brand.isEmpty ? 'Estación de servicio' : brand;
    return '$b $address, $place, Tucumán, Argentina';
  }

  /// Texto que se usa para el buscador de la lista.
  String get searchText => '$brandLabel $address $department'.toLowerCase();

  /// Lo que queda escrito en la carga de combustible.
  String get displayName => '$brandLabel · $address';
}

/// Localidad principal de cada departamento (para ubicar mejor la dirección).
const Map<String, String> kDepartmentPlace = {
  'San Miguel de Tucumán': 'San Miguel de Tucumán',
  'Cruz Alta': 'Cruz Alta',
  'Tafí Viejo': 'Tafí Viejo',
  'Trancas': 'Trancas',
  'Chiquiglasta': 'Concepción',
  'Yerba Buena': 'Yerba Buena',
  'Famaillá': 'Famaillá',
  'Leales': 'Leales',
  'Monteros': 'Monteros',
  'Nogales': 'Los Nogales',
  'Tafí del Valle': 'Tafí del Valle',
  'La Cocha': 'La Cocha',
  'J. Bautista Alberdi': 'Juan Bautista Alberdi',
  'Lules': 'Lules',
  'Río Seco': 'Río Seco',
  'Río Chico': 'Río Chico',
};

const String kEdenredPhone = '0810-999-4691';
const String kEdenredEmail = 'clientes-ar@edenred.com';

const List<Station> kStations = [
  // ---------------------------- San Miguel de Tucumán ----------------------
  Station('Axion', 'Av. Roca 3450', 'San Miguel de Tucumán'),
  Station('Shell', 'Viamonte 892', 'San Miguel de Tucumán'),
  Station('Axion', 'Emilio Castellar 1003', 'San Miguel de Tucumán'),
  Station('YPF', 'Av. Roca 1773', 'San Miguel de Tucumán'),
  Station('', 'Av. Siria 920', 'San Miguel de Tucumán'),
  Station('', 'Catamarca 353', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. Ejército del Norte 196', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. Mate de Luna 4089', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. Roca y 9 de Julio', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. Gobernador del Campo 1080', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. Roca y Constitución', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. Soldati 86', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. República del Siria 1125', 'San Miguel de Tucumán'),
  Station('Shell', 'Av. Mitre 385', 'San Miguel de Tucumán'),
  Station('Shell', 'Lavalle 2298', 'San Miguel de Tucumán'),
  Station('Refinor', 'Av. Juan B. Justo 1005', 'San Miguel de Tucumán'),
  Station('Refinor', 'Benjamín Aráoz 23', 'San Miguel de Tucumán'),
  Station('YPF', 'Av. Manuel Belgrano 4412', 'San Miguel de Tucumán'),
  // ------------------------------- Cruz Alta -------------------------------
  Station('Shell', 'Ruta Nac. 9 Km 1288, Banda del Río Salí', 'Cruz Alta'),
  Station('YPF', 'Av. San Martín 501, Banda del Río Salí', 'Cruz Alta'),
  Station('YPF', 'Ruta Nac. 9 Km 1284, Pacará', 'Cruz Alta'),
  Station('YPF', 'Juan Domingo Perón Km 2,5, Alderetes', 'Cruz Alta'),
  // ------------------------------- Tafí Viejo ------------------------------
  Station('Shell', 'Congreso 715', 'Tafí Viejo'),
  Station('', 'Ruta Prov. 341 Km 24,5, Raco', 'Tafí Viejo'),
  Station('Refinor', 'Av. Roca 210', 'Tafí Viejo'),
  Station('YPF', 'Av. Raúl Ricardo Alfonsín', 'Tafí Viejo'),
  // --------------------------------- Trancas -------------------------------
  Station('', 'Ruta 9 Km 1361', 'Trancas'),
  Station('Gulf', 'Ruta Prov. 311 Km 23, San Pedro de Colalao', 'Trancas'),
  Station('Puma', 'Ruta Nac. 9 Km 1349', 'Trancas'),
  // ------------------------------ Chiquiglasta -----------------------------
  Station('YPF', 'Av. del Bicentenario s/n, Concepción', 'Chiquiglasta'),
  Station('Shell', 'Ruta 38 y J. V. González, Concepción', 'Chiquiglasta'),
  Station('', 'Lamadrid 195', 'Chiquiglasta'),
  // ------------------------------- Yerba Buena -----------------------------
  Station('', 'Av. Aconquija 340', 'Yerba Buena'),
  Station('Refinor', 'Av. Aconquija 1931', 'Yerba Buena'),
  // -------------------------------- Famaillá -------------------------------
  Station('Shell', 'Ruta Nac. 38 esquina Av. Calchaquí', 'Famaillá'),
  Station('Refinor', 'Ruta 301', 'Famaillá'),
  // --------------------------------- Leales --------------------------------
  Station('Shell', 'Av. Alem y Ruta 157, Bella Vista', 'Leales'),
  Station('Shell', 'Ruta Prov. 306 Km 21', 'Leales'),
  // -------------------------------- Monteros -------------------------------
  Station('Shell', 'España y Ruta 38', 'Monteros'),
  Station('', 'Ruta Nac. 38 y Ruta Prov. 307, Acheral', 'Monteros'),
  // --------------------------------- Nogales -------------------------------
  Station('Shell', 'Ruta 9 Km 1304', 'Nogales'),
  Station('Dapsa', 'Ruta Nac. 9 Km 1308', 'Nogales'),
  // ------------------------------ Tafí del Valle ---------------------------
  Station('YPF', 'Presidente Perón esquina Túpac Amaru', 'Tafí del Valle'),
  Station('', 'Ruta Prov. 307 Km 60', 'Tafí del Valle'),
  // -------------------------------- La Cocha -------------------------------
  Station('Shell', 'Ruta Nac. 38 Km 688', 'La Cocha'),
  Station('YPF', 'Ruta Nac. 38 Km 688,9', 'La Cocha'),
  // --------------------------- J. Bautista Alberdi -------------------------
  Station('Refinor', 'Ruta Nac. 38 Km 712', 'J. Bautista Alberdi'),
  // --------------------------------- Lules ---------------------------------
  Station('', 'Av. 9 de Julio (esq. Ruta 301)', 'Lules'),
  // -------------------------------- Río Seco -------------------------------
  Station('YPF', 'Ruta Nac. 38 y Córdoba de Tucumán', 'Río Seco'),
  // -------------------------------- Río Chico ------------------------------
  Station('YPF', 'Vélez Sarsfield y Bernardino Rivadavia', 'Río Chico'),
];

/// Marcas que aparecen en la lista (para los filtros).
List<String> stationBrands() {
  final set = <String>{for (final s in kStations) s.brandLabel};
  return set.toList()..sort();
}
