import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/property_media.dart';
import 'package:vrent/features/media/models/property_media_collection.dart';
import 'package:vrent/features/media/models/property_media_filter.dart';

void main() {
  PropertyMedia createMedia({
    String id = 'media-001',
    String fileName = 'bedroom.jpg',
    String caption = '',
    PropertyMediaType type = PropertyMediaType.image,
    PropertyMediaStatus status = PropertyMediaStatus.ready,
    bool isCover = false,
    int fileSize = 1024,
    int sortOrder = 0,
    DateTime? createdAt,
  }) {
    return PropertyMedia(
      id: id,
      propertyId: 'property-001',
      ownerId: 'owner-001',
      type: type,
      status: status,
      objectKey: 'properties/test/$id',
      fileName: fileName,
      contentType: type == PropertyMediaType.video ? 'video/mp4' : 'image/webp',
      fileSize: fileSize,
      caption: caption,
      isCover: isCover,
      sortOrder: sortOrder,
      createdAt: createdAt,
    );
  }

  test('Creates empty media collection', () {
    final collection = PropertyMediaCollection.empty();

    expect(collection.isEmpty, isTrue);
    expect(collection.totalItems, 0);
    expect(collection.hasCover, isFalse);
  });

  test('Counts photographs', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'first'),
        createMedia(id: 'second'),
      ],
    );

    expect(collection.photographCount, 2);
    expect(collection.readyCount, 2);
  });

  test('Separates media types', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'photo'),

        createMedia(id: 'video', type: PropertyMediaType.video),

        createMedia(id: 'panorama', type: PropertyMediaType.panorama),
      ],
    );

    expect(collection.photographCount, 1);
    expect(collection.videoCount, 1);
    expect(collection.panoramaCount, 1);
  });

  test('Counts active uploads', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'pending', status: PropertyMediaStatus.pending),

        createMedia(id: 'processing', status: PropertyMediaStatus.processing),
      ],
    );

    expect(collection.activeUploadCount, 2);
    expect(collection.hasActiveUploads, isTrue);
  });

  test('Identifies failed uploads', () {
    final collection = PropertyMediaCollection(
      items: [createMedia(status: PropertyMediaStatus.failed)],
    );

    expect(collection.failedCount, 1);
    expect(collection.hasFailedUploads, isTrue);
  });

  test('Excludes deleted media from visible items', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'ready'),

        createMedia(id: 'deleted', status: PropertyMediaStatus.deleted),
      ],
    );

    expect(collection.visibleItems.length, 1);
    expect(collection.photographCount, 1);
  });

  test('Finds explicitly selected cover', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'first'),

        createMedia(id: 'cover', isCover: true),
      ],
    );

    expect(collection.coverPhotograph?.id, 'cover');
    expect(collection.hasSelectedCover, isTrue);
  });

  test('Uses first ready photo as fallback cover', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'first'),
        createMedia(id: 'second'),
      ],
    );

    expect(collection.coverPhotograph?.id, 'first');
    expect(collection.hasSelectedCover, isFalse);
  });

  test('Does not use pending photo as cover', () {
    final collection = PropertyMediaCollection(
      items: [createMedia(isCover: true, status: PropertyMediaStatus.pending)],
    );

    expect(collection.coverPhotograph, isNull);
  });

  test('Does not use video as cover', () {
    final collection = PropertyMediaCollection(
      items: [createMedia(isCover: true, type: PropertyMediaType.video)],
    );

    expect(collection.coverPhotograph, isNull);
  });

  test('Calculates finalized media size', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'ready', fileSize: 2048),

        createMedia(
          id: 'pending',
          fileSize: 4096,
          status: PropertyMediaStatus.pending,
        ),
      ],
    );

    expect(collection.readyBytes, 2048);
    expect(collection.formattedReadySize, '2.0 KiB');
  });

  test('Finds media by ID', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'first'),
        createMedia(id: 'second'),
      ],
    );

    expect(collection.findById('second')?.id, 'second');

    expect(collection.findById('missing'), isNull);
  });

  test('Searches media filenames', () {
    final collection = PropertyMediaCollection(
      items: [
        createMedia(id: 'bedroom', fileName: 'bedroom.jpg'),

        createMedia(id: 'kitchen', fileName: 'kitchen.jpg'),
      ],
    );

    expect(collection.search('BEDROOM').single.id, 'bedroom');
  });

  test('Searches media captions', () {
    final collection = PropertyMediaCollection(
      items: [createMedia(caption: 'Private room with balcony')],
    );

    expect(collection.search('balcony').length, 1);
  });

  test('Filters photographs', () {
    const query = PropertyMediaQuery(filter: PropertyMediaFilter.photographs);

    final result = query.apply([
      createMedia(id: 'photo'),

      createMedia(id: 'video', type: PropertyMediaType.video),
    ]);

    expect(result.single.id, 'photo');
  });

  test('Filters uploading media', () {
    const query = PropertyMediaQuery(filter: PropertyMediaFilter.uploading);

    final result = query.apply([
      createMedia(id: 'ready'),

      createMedia(id: 'pending', status: PropertyMediaStatus.pending),
    ]);

    expect(result.single.id, 'pending');
  });

  test('Filters failed media', () {
    const query = PropertyMediaQuery(filter: PropertyMediaFilter.failed);

    final result = query.apply([
      createMedia(id: 'ready'),

      createMedia(id: 'failed', status: PropertyMediaStatus.failed),
    ]);

    expect(result.single.id, 'failed');
  });

  test('Sorts largest files first', () {
    const query = PropertyMediaQuery(sort: PropertyMediaSort.largest);

    final result = query.apply([
      createMedia(id: 'small', fileSize: 100),
      createMedia(id: 'large', fileSize: 1000),
    ]);

    expect(result.first.id, 'large');
  });

  test('Sorts newest media first', () {
    const query = PropertyMediaQuery(sort: PropertyMediaSort.newest);

    final result = query.apply([
      createMedia(id: 'old', createdAt: DateTime(2026, 1, 1)),

      createMedia(id: 'new', createdAt: DateTime(2026, 12, 1)),
    ]);

    expect(result.first.id, 'new');
  });

  test('Sorts selected cover first', () {
    const query = PropertyMediaQuery();

    final result = query.apply([
      createMedia(id: 'first', sortOrder: 0),

      createMedia(id: 'cover', sortOrder: 10, isCover: true),
    ]);

    expect(result.first.id, 'cover');
  });

  test('Combines search and category filters', () {
    const query = PropertyMediaQuery(
      search: 'bedroom',
      filter: PropertyMediaFilter.photographs,
    );

    final result = query.apply([
      createMedia(id: 'photo', fileName: 'bedroom.jpg'),

      createMedia(
        id: 'video',
        fileName: 'bedroom.mp4',
        type: PropertyMediaType.video,
      ),

      createMedia(id: 'kitchen', fileName: 'kitchen.jpg'),
    ]);

    expect(result.single.id, 'photo');
  });

  test('Collection items are immutable', () {
    final collection = PropertyMediaCollection(items: [createMedia()]);

    expect(() => collection.items.clear(), throwsUnsupportedError);
  });
}
