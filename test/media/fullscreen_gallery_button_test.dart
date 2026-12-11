import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/property_media.dart';
import 'package:vrent/features/media/widgets/fullscreen_gallery_button.dart';

PropertyMedia createMedia({
  String id = 'photo-1',
  PropertyMediaType type = PropertyMediaType.image,
  PropertyMediaStatus status = PropertyMediaStatus.ready,
}) {
  return PropertyMedia(
    id: id,
    propertyId: 'property-1',
    ownerId: 'owner-1',
    type: type,
    objectKey: 'test/$id',
    fileName: '$id.jpg',
    contentType: 'image/jpeg',
    fileSize: 1024,
    status: status,
  );
}

Widget createTestApp({
  required List<PropertyMedia> photographs,
  int selectedIndex = 0,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: FullscreenGalleryButton(
          photographs: photographs,
          selectedIndex: selectedIndex,
        ),
      ),
    ),
  );
}

void main() {
  group('FullscreenGalleryButton', () {
    testWidgets('hides button when collection is empty', (tester) async {
      await tester.pumpWidget(createTestApp(photographs: []));

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('displays button for ready photograph', (tester) async {
      await tester.pumpWidget(createTestApp(photographs: [createMedia()]));

      expect(find.byTooltip('Open fullscreen gallery'), findsOneWidget);
    });

    testWidgets('hides button for pending photograph', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [createMedia(status: PropertyMediaStatus.pending)],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('hides button for processing photograph', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [createMedia(status: PropertyMediaStatus.processing)],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('hides button for failed photograph', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [createMedia(status: PropertyMediaStatus.failed)],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('hides button for deleted photograph', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [createMedia(status: PropertyMediaStatus.deleted)],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('hides button for deleting photograph', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [createMedia(status: PropertyMediaStatus.deleting)],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('excludes video walkthroughs', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [createMedia(type: PropertyMediaType.video)],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('excludes panorama media', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [createMedia(type: PropertyMediaType.panorama)],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsNothing);
    });

    testWidgets('accepts mixed media containing ready photographs', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestApp(
          photographs: [
            createMedia(id: 'video-1', type: PropertyMediaType.video),
            createMedia(id: 'pending-1', status: PropertyMediaStatus.pending),
            createMedia(id: 'ready-1'),
          ],
        ),
      );

      expect(find.byTooltip('Open fullscreen gallery'), findsOneWidget);
    });
  });
}
