import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/property_media.dart';
import 'package:vrent/features/media/widgets/owner_panorama_panel.dart';
import 'package:vrent/features/media/widgets/fullscreen_panorama_button.dart';
import 'package:vrent/features/media/widgets/property_panorama_gallery.dart';

PropertyMedia createMedia({
  String id = 'panorama-1',
  PropertyMediaType type = PropertyMediaType.panorama,
  PropertyMediaStatus status = PropertyMediaStatus.ready,
  String caption = 'Private bedroom virtual tour',
}) {
  return PropertyMedia(
    id: id,
    propertyId: 'property-1',
    ownerId: 'owner-1',
    type: type,
    status: status,
    objectKey: 'test/$id.jpg',
    fileName: '$id.jpg',
    contentType: 'image/jpeg',
    fileSize: 4194304,
    width: 4096,
    height: 2048,
    caption: caption,
  );
}

Widget buildTestApp(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

Finder addPanoramaButton() {
  return find.widgetWithText(ElevatedButton, 'Prepare 360° panorama');
}

void main() {
  group('OwnerPanoramaPanel', () {
    testWidgets('displays empty panorama state', (tester) async {
      await tester.pumpWidget(
        buildTestApp(const OwnerPanoramaPanel(panoramas: [])),
      );

      expect(find.text('No virtual tours yet'), findsOneWidget);

      expect(find.text('0 / 8'), findsOneWidget);
    });

    testWidgets('displays ready panorama', (tester) async {
      await tester.pumpWidget(
        buildTestApp(OwnerPanoramaPanel(panoramas: [createMedia()])),
      );

      expect(find.text('Virtual tour 1'), findsOneWidget);

      expect(find.text('1 / 8'), findsOneWidget);

      expect(find.text('Preview virtual tour'), findsOneWidget);
    });

    testWidgets('displays panorama caption', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(caption: 'Shared kitchen area')],
          ),
        ),
      );

      expect(find.text('Shared kitchen area'), findsOneWidget);
    });

    testWidgets('excludes ordinary photographs', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(type: PropertyMediaType.image)],
          ),
        ),
      );

      expect(find.text('No virtual tours yet'), findsOneWidget);

      expect(find.text('0 / 8'), findsOneWidget);
    });

    testWidgets('excludes video media', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(type: PropertyMediaType.video)],
          ),
        ),
      );

      expect(find.text('No virtual tours yet'), findsOneWidget);
    });

    testWidgets('excludes deleted panoramas', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(status: PropertyMediaStatus.deleted)],
          ),
        ),
      );

      expect(find.text('0 / 8'), findsOneWidget);

      expect(find.text('No virtual tours yet'), findsOneWidget);
    });

    testWidgets('pending panorama occupies a slot', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(status: PropertyMediaStatus.pending)],
          ),
        ),
      );

      expect(find.text('1 / 8'), findsOneWidget);

      expect(find.text('Preview virtual tour'), findsNothing);
    });

    testWidgets('processing panorama occupies a slot', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(status: PropertyMediaStatus.processing)],
          ),
        ),
      );

      expect(find.text('1 / 8'), findsOneWidget);

      expect(find.text('Preview virtual tour'), findsNothing);
    });

    testWidgets('failed panorama cannot be previewed', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(status: PropertyMediaStatus.failed)],
          ),
        ),
      );

      expect(
        find.text('This panorama could not be processed.'),
        findsOneWidget,
      );

      expect(find.text('Preview virtual tour'), findsNothing);
    });

    testWidgets('deleting panorama occupies a slot', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: [createMedia(status: PropertyMediaStatus.deleting)],
          ),
        ),
      );

      expect(find.text('1 / 8'), findsOneWidget);

      expect(find.text('Preview virtual tour'), findsNothing);
    });

    testWidgets('disables adding when allowance is reached', (tester) async {
      final panoramas = List.generate(
        8,
        (index) => createMedia(id: 'panorama-$index'),
      );

      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(panoramas: panoramas, onAddPanorama: () {}),
        ),
      );

      expect(find.text('8 / 8'), findsOneWidget);

      final button = tester.widget<ElevatedButton>(addPanoramaButton());

      expect(button.onPressed, isNull);
    });

    testWidgets('disables adding when panel is disabled', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: const [],
            enabled: false,
            onAddPanorama: () {},
          ),
        ),
      );

      final button = tester.widget<ElevatedButton>(addPanoramaButton());

      expect(button.onPressed, isNull);
    });

    testWidgets('invokes panorama preparation callback', (tester) async {
      var invoked = false;

      await tester.pumpWidget(
        buildTestApp(
          OwnerPanoramaPanel(
            panoramas: const [],
            onAddPanorama: () {
              invoked = true;
            },
          ),
        ),
      );

      await tester.ensureVisible(addPanoramaButton());

      await tester.tap(addPanoramaButton());

      await tester.pump();

      expect(invoked, isTrue);
    });

    testWidgets('disables adding without callback', (tester) async {
      await tester.pumpWidget(
        buildTestApp(const OwnerPanoramaPanel(panoramas: [])),
      );

      final button = tester.widget<ElevatedButton>(addPanoramaButton());

      expect(button.onPressed, isNull);
    });
  });

  group('FullscreenPanoramaButton', () {
    testWidgets('appears for ready panorama', (tester) async {
      await tester.pumpWidget(
        buildTestApp(FullscreenPanoramaButton(media: createMedia())),
      );

      expect(find.byIcon(Icons.fullscreen), findsOneWidget);
    });

    testWidgets('hidden for pending panorama', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          FullscreenPanoramaButton(
            media: createMedia(status: PropertyMediaStatus.pending),
          ),
        ),
      );

      expect(find.byIcon(Icons.fullscreen), findsNothing);
    });

    testWidgets('hidden for failed panorama', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          FullscreenPanoramaButton(
            media: createMedia(status: PropertyMediaStatus.failed),
          ),
        ),
      );

      expect(find.byIcon(Icons.fullscreen), findsNothing);
    });

    testWidgets('hidden for ordinary photographs', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          FullscreenPanoramaButton(
            media: createMedia(type: PropertyMediaType.image),
          ),
        ),
      );

      expect(find.byIcon(Icons.fullscreen), findsNothing);
    });

    testWidgets('hidden for video media', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          FullscreenPanoramaButton(
            media: createMedia(type: PropertyMediaType.video),
          ),
        ),
      );

      expect(find.byIcon(Icons.fullscreen), findsNothing);
    });
  });

  group('PropertyPanoramaGallery', () {
    testWidgets('displays empty state', (tester) async {
      await tester.pumpWidget(
        buildTestApp(const PropertyPanoramaGallery(panoramas: [])),
      );

      expect(find.text('No virtual tours available'), findsOneWidget);
    });

    testWidgets('filters non-ready panoramas', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          PropertyPanoramaGallery(
            panoramas: [
              createMedia(id: 'pending-1', status: PropertyMediaStatus.pending),
              createMedia(id: 'failed-1', status: PropertyMediaStatus.failed),
              createMedia(id: 'deleted-1', status: PropertyMediaStatus.deleted),
            ],
          ),
        ),
      );

      expect(find.text('No virtual tours available'), findsOneWidget);
    });

    testWidgets('filters non-panorama media', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          PropertyPanoramaGallery(
            panoramas: [
              createMedia(id: 'photo-1', type: PropertyMediaType.image),
              createMedia(id: 'video-1', type: PropertyMediaType.video),
            ],
          ),
        ),
      );

      expect(find.text('No virtual tours available'), findsOneWidget);
    });
  });
}
