import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/panorama_view_state.dart';
import 'package:vrent/features/media/services/panorama_navigation_controller.dart';

void main() {
  late PanoramaNavigationController controller;

  setUp(() {
    controller = PanoramaNavigationController();
  });

  tearDown(() {
    controller.dispose();
  });

  group('PanoramaNavigationController', () {
    test('starts with default viewing state', () {
      expect(controller.longitude, 0);
      expect(controller.latitude, 0);
      expect(controller.zoom, 1);
      expect(controller.enabled, isTrue);
    });

    test('rotates right by 15 degrees', () {
      controller.rotateRight();

      expect(controller.longitude, 15);
    });

    test('rotates left and wraps longitude', () {
      controller.rotateLeft();

      expect(controller.longitude, 345);
    });

    test('wraps longitude above 360 degrees', () {
      controller.setView(longitude: 350);

      controller.rotateRight();

      expect(controller.longitude, 5);
    });

    test('looks upward by 10 degrees', () {
      controller.lookUp();

      expect(controller.latitude, 10);
    });

    test('looks downward by 10 degrees', () {
      controller.lookDown();

      expect(controller.latitude, -10);
    });

    test('limits upward viewing angle', () {
      controller.setView(latitude: 80);

      controller.lookUp();

      expect(controller.latitude, 85);
    });

    test('limits downward viewing angle', () {
      controller.setView(latitude: -80);

      controller.lookDown();

      expect(controller.latitude, -85);
    });

    test('increases zoom', () {
      controller.zoomIn();

      expect(controller.zoom, 1.25);
    });

    test('decreases zoom', () {
      controller.setView(zoom: 2);

      controller.zoomOut();

      expect(controller.zoom, 1.75);
    });

    test('prevents zoom below minimum', () {
      controller.zoomOut();

      expect(controller.zoom, 1);
      expect(controller.canZoomOut, isFalse);
    });

    test('prevents zoom above maximum', () {
      controller.setView(zoom: 3);

      controller.zoomIn();

      expect(controller.zoom, 3);
      expect(controller.canZoomIn, isFalse);
    });

    test('clamps manually assigned zoom', () {
      controller.setView(zoom: 100);

      expect(controller.zoom, 3);

      controller.setView(zoom: -10);

      expect(controller.zoom, 1);
    });

    test('resets viewing state', () {
      controller.setView(longitude: 90, latitude: 30, zoom: 2);

      controller.reset();

      expect(controller.longitude, 0);
      expect(controller.latitude, 0);
      expect(controller.zoom, 1);
    });

    test('notifies listeners after navigation', () {
      var notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      controller.rotateRight();

      expect(notifications, 1);
    });

    test('does not notify for unchanged state', () {
      var notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      controller.setView(longitude: 0);

      expect(notifications, 0);
    });

    test('disables navigation', () {
      controller.setEnabled(false);

      controller.rotateRight();
      controller.lookUp();
      controller.zoomIn();

      expect(controller.longitude, 0);
      expect(controller.latitude, 0);
      expect(controller.zoom, 1);
    });

    test('allows navigation after re-enabling', () {
      controller.setEnabled(false);

      controller.setEnabled(true);

      controller.rotateRight();

      expect(controller.longitude, 15);
    });

    test('rejects non-finite longitude', () {
      controller.setView(longitude: double.nan);

      expect(controller.longitude, 0);
    });

    test('rejects non-finite latitude', () {
      controller.setView(latitude: double.infinity);

      expect(controller.latitude, 0);
    });

    test('rejects non-finite zoom', () {
      controller.setView(zoom: double.infinity);

      expect(controller.zoom, 1);
    });

    test('supports custom initial state', () {
      final custom = PanoramaNavigationController(
        initialState: const PanoramaViewState(
          longitude: 90,
          latitude: 20,
          zoom: 2,
        ),
      );

      addTearDown(custom.dispose);

      expect(custom.longitude, 90);
      expect(custom.latitude, 20);
      expect(custom.zoom, 2);
    });
  });
}
