import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/panorama_view_state.dart';

void main() {
  group('PanoramaViewState', () {
    test('initial viewing state', () {
      final state = PanoramaViewState.initial();

      expect(state.longitude, 0);
      expect(state.latitude, 0);
      expect(state.zoom, 1);
    });

    test('rotates right', () {
      final state = PanoramaViewState.initial().rotateRight();

      expect(state.longitude, 15);
    });

    test('rotates left across zero', () {
      final state = PanoramaViewState.initial().rotateLeft();

      expect(state.longitude, 345);
    });

    test('normalizes longitude above 360', () {
      expect(PanoramaViewState.normalizeLongitude(375), 15);
    });

    test('normalizes negative longitude', () {
      expect(PanoramaViewState.normalizeLongitude(-90), 270);
    });

    test('looks upward', () {
      final state = PanoramaViewState.initial().lookUp();

      expect(state.latitude, 10);
    });

    test('looks downward', () {
      final state = PanoramaViewState.initial().lookDown();

      expect(state.latitude, -10);
    });

    test('limits upward viewing angle', () {
      final state = PanoramaViewState.initial().lookUp(degrees: 100);

      expect(state.latitude, 85);
    });

    test('limits downward viewing angle', () {
      final state = PanoramaViewState.initial().lookDown(degrees: 100);

      expect(state.latitude, -85);
    });

    test('increases zoom', () {
      final state = PanoramaViewState.initial().zoomIn();

      expect(state.zoom, 1.25);
    });

    test('limits minimum zoom', () {
      final state = PanoramaViewState.initial().zoomOut();

      expect(state.zoom, 1);
      expect(state.canZoomOut, false);
    });

    test('limits maximum zoom', () {
      final state = PanoramaViewState.initial().copyWith(zoom: 10);

      expect(state.zoom, 3);
      expect(state.canZoomIn, false);
    });

    test('returns relative direction labels', () {
      final initial = PanoramaViewState.initial();

      expect(initial.direction, 'Front');

      expect(initial.copyWith(longitude: 90).direction, 'Right');

      expect(initial.copyWith(longitude: 180).direction, 'Back');

      expect(initial.copyWith(longitude: 270).direction, 'Left');
    });

    test('formats heading', () {
      final state = PanoramaViewState.initial().copyWith(longitude: 90);

      expect(state.formattedHeading, '90°');
    });

    test('formats zoom', () {
      final state = PanoramaViewState.initial().copyWith(zoom: 2);

      expect(state.formattedZoom, '2.0×');
    });

    test('handles invalid numeric values', () {
      final state = PanoramaViewState.initial().copyWith(
        longitude: double.nan,
        latitude: double.infinity,
        zoom: double.nan,
      );

      expect(state.longitude, 0);
      expect(state.latitude, 0);
      expect(state.zoom, 1);
    });

    test('resets all viewing parameters', () {
      final state = PanoramaViewState.initial()
          .rotateRight()
          .lookUp()
          .zoomIn()
          .reset();

      expect(state.longitude, 0);
      expect(state.latitude, 0);
      expect(state.zoom, 1);
    });

    test('does not modify original state', () {
      final original = PanoramaViewState.initial();

      final updated = original.rotateRight();

      expect(original.longitude, 0);
      expect(updated.longitude, 15);
    });
  });
}
