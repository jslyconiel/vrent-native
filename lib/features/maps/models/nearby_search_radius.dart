enum NearbySearchRadius {
  meters500(500, '500 m'),
  kilometer1(1000, '1 km'),
  kilometers3(3000, '3 km'),
  kilometers5(5000, '5 km'),
  kilometers10(10000, '10 km');

  final double meters;

  final String label;

  const NearbySearchRadius(this.meters, this.label);

  double get kilometers => meters / 1000;

  static const NearbySearchRadius defaultRadius =
      NearbySearchRadius.kilometers3;

  bool containsDistance(double distanceMeters) {
    return distanceMeters.isFinite &&
        distanceMeters >= 0 &&
        distanceMeters <= meters;
  }

  static NearbySearchRadius fromMeters(double meters) {
    for (final radius in values) {
      if (radius.meters == meters) {
        return radius;
      }
    }

    return defaultRadius;
  }
}
