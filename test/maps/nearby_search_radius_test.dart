import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/nearby_search_radius.dart';

void main() {
  group('NearbySearchRadius', () {
    test('contains five supported radius options', () {
      expect(NearbySearchRadius.values.length, 5);
    });

    test('default radius is three kilometers', () {
      expect(NearbySearchRadius.defaultRadius, NearbySearchRadius.kilometers3);
    });

    test('500 meter radius is correct', () {
      expect(NearbySearchRadius.meters500.meters, 500);
    });

    test('one kilometer radius is correct', () {
      expect(NearbySearchRadius.kilometer1.meters, 1000);
    });

    test('three kilometer radius is correct', () {
      expect(NearbySearchRadius.kilometers3.meters, 3000);
    });

    test('five kilometer radius is correct', () {
      expect(NearbySearchRadius.kilometers5.meters, 5000);
    });

    test('ten kilometer radius is correct', () {
      expect(NearbySearchRadius.kilometers10.meters, 10000);
    });

    test('converts meters to kilometers', () {
      expect(NearbySearchRadius.meters500.kilometers, 0.5);
    });

    test('includes distances within radius', () {
      expect(NearbySearchRadius.kilometer1.containsDistance(750), isTrue);
    });

    test('includes exact radius boundary', () {
      expect(NearbySearchRadius.kilometer1.containsDistance(1000), isTrue);
    });

    test('excludes distances outside radius', () {
      expect(NearbySearchRadius.kilometer1.containsDistance(1001), isFalse);
    });

    test('accepts zero distance', () {
      expect(NearbySearchRadius.meters500.containsDistance(0), isTrue);
    });

    test('rejects negative distance', () {
      expect(NearbySearchRadius.kilometers3.containsDistance(-1), isFalse);
    });

    test('rejects infinite distance', () {
      expect(
        NearbySearchRadius.kilometers3.containsDistance(double.infinity),
        isFalse,
      );
    });

    test('rejects NaN distance', () {
      expect(
        NearbySearchRadius.kilometers3.containsDistance(double.nan),
        isFalse,
      );
    });

    test('resolves supported radius from meters', () {
      expect(
        NearbySearchRadius.fromMeters(5000),
        NearbySearchRadius.kilometers5,
      );
    });

    test('unsupported radius returns default', () {
      expect(
        NearbySearchRadius.fromMeters(2500),
        NearbySearchRadius.defaultRadius,
      );
    });

    test('radius labels are correct', () {
      expect(NearbySearchRadius.values.map((radius) => radius.label).toList(), [
        '500 m',
        '1 km',
        '3 km',
        '5 km',
        '10 km',
      ]);
    });
  });
}
