class OroquietaBarangays {
  const OroquietaBarangays._();

  static const String cityCode = '1004209000';

  static const List<String> names = [
    'Apil',
    'Binuangan',
    'Bolibol',
    'Buenavista',
    'Bunga',
    'Buntawan',
    'Burgos',
    'Canubay',
    'Ciriaco C. Pastrano',
    'Clarin Settlement',
    'Dolipos Alto',
    'Dolipos Bajo',
    'Dulapo',
    'Dullan Norte',
    'Dullan Sur',
    'Lamac Lower',
    'Lamac Upper',
    'Langcangan Lower',
    'Langcangan Proper',
    'Langcangan Upper',
    'Layawan',
    'Loboc Lower',
    'Loboc Upper',
    'Malindang',
    'Mialen',
    'Mobod',
    'Paypayan',
    'Pines',
    'Poblacion I',
    'Poblacion II',
    'Rizal Lower',
    'Rizal Upper',
    'San Vicente Alto',
    'San Vicente Bajo',
    'Sebucal',
    'Senote',
    'Taboc Norte',
    'Taboc Sur',
    'Talairon',
    'Talic',
    'Tipan',
    'Toliyok',
    'Tuyabang Alto',
    'Tuyabang Bajo',
    'Tuyabang Proper',
    'Victoria',
    'Villaflor',
  ];

  static const Map<String, String> _aliases = {
    'poblacion 1': 'Poblacion I',
    'poblacion 2': 'Poblacion II',
    'ciriaco pastrano': 'Ciriaco C. Pastrano',
    'ciriaco c pastrano': 'Ciriaco C. Pastrano',
    'lower lamac': 'Lamac Lower',
    'upper lamac': 'Lamac Upper',
    'lower langcangan': 'Langcangan Lower',
    'upper langcangan': 'Langcangan Upper',
    'lower loboc': 'Loboc Lower',
    'upper loboc': 'Loboc Upper',
    'lower rizal': 'Rizal Lower',
    'upper rizal': 'Rizal Upper',
  };

  static int get totalCount => names.length;

  static String _normalize(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^(barangay|brgy\.?)\s+'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static String? canonicalName(String value) {
    final normalized = _normalize(value);

    if (_aliases.containsKey(normalized)) {
      return _aliases[normalized];
    }

    for (final name in names) {
      if (name.toLowerCase() == normalized) {
        return name;
      }
    }

    return null;
  }

  static bool isValid(String value) {
    return canonicalName(value) != null;
  }

  static String requireValid(String value) {
    final result = canonicalName(value);

    if (result == null) {
      throw const FormatException('Select a valid barangay in Oroquieta City.');
    }

    return result;
  }

  static List<String> search(String query) {
    final normalized = _normalize(query);

    if (normalized.isEmpty) {
      return names;
    }

    final canonical = canonicalName(query);

    if (canonical != null) {
      return List.unmodifiable([canonical]);
    }

    return List.unmodifiable(
      names.where((name) => name.toLowerCase().contains(normalized)),
    );
  }
}
