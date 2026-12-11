import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/panorama_view_state.dart';
import 'package:vrent/features/media/widgets/panorama_navigation_controls.dart';

Widget buildTestApp(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

Finder findControlButton(String tooltip) {
  return find.byWidgetPredicate(
    (widget) => widget is IconButton && widget.tooltip == tooltip,
    description: 'IconButton with tooltip "$tooltip"',
  );
}

void main() {
  group('PanoramaNavigationControls', () {
    testWidgets('displays initial heading and zoom', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const PanoramaNavigationControls(viewState: PanoramaViewState()),
        ),
      );

      expect(find.text('0°'), findsOneWidget);
      expect(find.text('1.0×'), findsOneWidget);
      expect(find.text('Front'), findsOneWidget);
    });

    testWidgets('invokes rotate left callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(),
            onRotateLeft: () {
              invoked = true;
            },
          ),
        ),
      );

      final finder = findControlButton('Rotate left');

      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('invokes rotate right callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(),
            onRotateRight: () {
              invoked = true;
            },
          ),
        ),
      );

      final finder = findControlButton('Rotate right');

      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('invokes look up callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(),
            onLookUp: () {
              invoked = true;
            },
          ),
        ),
      );

      final finder = findControlButton('Look up');

      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('invokes look down callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(),
            onLookDown: () {
              invoked = true;
            },
          ),
        ),
      );

      final finder = findControlButton('Look down');

      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('disables zoom out at minimum zoom', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(),
            onZoomOut: () {},
          ),
        ),
      );

      final finder = findControlButton('Zoom out');

      expect(finder, findsOneWidget);

      final button = tester.widget<IconButton>(finder);

      expect(button.onPressed, isNull);
    });

    testWidgets('disables zoom in at maximum zoom', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(zoom: 3),
            onZoomIn: () {},
          ),
        ),
      );

      final finder = findControlButton('Zoom in');

      expect(finder, findsOneWidget);

      final button = tester.widget<IconButton>(finder);

      expect(button.onPressed, isNull);
    });

    testWidgets('invokes zoom in callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(),
            onZoomIn: () {
              invoked = true;
            },
          ),
        ),
      );

      final finder = findControlButton('Zoom in');

      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('invokes zoom out callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(zoom: 2),
            onZoomOut: () {
              invoked = true;
            },
          ),
        ),
      );

      final finder = findControlButton('Zoom out');

      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('invokes reset callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(
              longitude: 90,
              latitude: 20,
              zoom: 2,
            ),
            onReset: () {
              invoked = true;
            },
          ),
        ),
      );

      final finder = find.text('Reset viewing angle');

      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('disables navigation when controls are disabled', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestApp(
          PanoramaNavigationControls(
            viewState: const PanoramaViewState(zoom: 2),
            enabled: false,
            onRotateLeft: () {},
            onRotateRight: () {},
            onLookUp: () {},
            onLookDown: () {},
            onZoomIn: () {},
            onZoomOut: () {},
            onReset: () {},
          ),
        ),
      );

      for (final tooltip in [
        'Rotate left',
        'Rotate right',
        'Look up',
        'Look down',
        'Zoom in',
        'Zoom out',
      ]) {
        final finder = findControlButton(tooltip);

        expect(finder, findsOneWidget, reason: 'Missing button: $tooltip');

        final button = tester.widget<IconButton>(finder);

        expect(button.onPressed, isNull, reason: '$tooltip should be disabled');
      }

      final resetFinder = find.widgetWithText(
        OutlinedButton,
        'Reset viewing angle',
      );

      expect(resetFinder, findsOneWidget);

      final resetButton = tester.widget<OutlinedButton>(resetFinder);

      expect(resetButton.onPressed, isNull);
    });

    testWidgets('displays updated heading and direction', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const PanoramaNavigationControls(
            viewState: PanoramaViewState(longitude: 90, zoom: 2),
          ),
        ),
      );

      expect(find.text('90°'), findsOneWidget);
      expect(find.text('Right'), findsOneWidget);
      expect(find.text('2.0×'), findsOneWidget);
    });
  });
}
