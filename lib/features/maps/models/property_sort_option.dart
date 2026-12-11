enum PropertySortOption {
  nearest(
    'Nearest to my location',
    'Properties closest to your selected location.',
  ),

  lowestPrice('Lowest monthly rent', 'Most affordable properties first.'),

  highestPrice('Highest monthly rent', 'Highest-priced properties first.'),

  mostAvailable(
    'Most available spaces',
    'Properties with more available spaces first.',
  ),

  alphabetical('Property name (A-Z)', 'Properties arranged alphabetically.'),

  verifiedFirst(
    'Verified owners first',
    'Properties belonging to verified owners first.',
  );

  final String label;

  final String description;

  const PropertySortOption(this.label, this.description);

  bool get requiresLocation => this == PropertySortOption.nearest;

  static const PropertySortOption defaultOption =
      PropertySortOption.lowestPrice;

  static List<PropertySortOption> availableOptions({
    required bool hasLocation,
  }) {
    return List<PropertySortOption>.unmodifiable(
      values.where((option) => !option.requiresLocation || hasLocation),
    );
  }

  PropertySortOption resolve({required bool hasLocation}) {
    if (requiresLocation && !hasLocation) {
      return defaultOption;
    }

    return this;
  }
}
