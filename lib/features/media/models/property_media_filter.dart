import 'property_media.dart';

enum PropertyMediaFilter {
  all,
  photographs,
  videos,
  panoramas,
  uploading,
  failed,
}

extension PropertyMediaFilterExtension on PropertyMediaFilter {
  String get label {
    switch (this) {
      case PropertyMediaFilter.all:
        return 'All media';

      case PropertyMediaFilter.photographs:
        return 'Photographs';

      case PropertyMediaFilter.videos:
        return 'Videos';

      case PropertyMediaFilter.panoramas:
        return '360° Tours';

      case PropertyMediaFilter.uploading:
        return 'Uploading';

      case PropertyMediaFilter.failed:
        return 'Failed';
    }
  }

  bool matches(PropertyMedia media) {
    if (media.isDeleted) {
      return false;
    }

    switch (this) {
      case PropertyMediaFilter.all:
        return true;

      case PropertyMediaFilter.photographs:
        return media.isImage;

      case PropertyMediaFilter.videos:
        return media.isVideo;

      case PropertyMediaFilter.panoramas:
        return media.isPanorama;

      case PropertyMediaFilter.uploading:
        return media.isPending || media.isProcessing;

      case PropertyMediaFilter.failed:
        return media.isFailed;
    }
  }
}

enum PropertyMediaSort {
  displayOrder,
  newest,
  oldest,
  largest,
  smallest,
  alphabetical,
}

extension PropertyMediaSortExtension on PropertyMediaSort {
  String get label {
    switch (this) {
      case PropertyMediaSort.displayOrder:
        return 'Display order';

      case PropertyMediaSort.newest:
        return 'Newest first';

      case PropertyMediaSort.oldest:
        return 'Oldest first';

      case PropertyMediaSort.largest:
        return 'Largest file';

      case PropertyMediaSort.smallest:
        return 'Smallest file';

      case PropertyMediaSort.alphabetical:
        return 'Name A–Z';
    }
  }

  int compare(PropertyMedia first, PropertyMedia second) {
    final firstDate = first.createdAt?.millisecondsSinceEpoch ?? 0;

    final secondDate = second.createdAt?.millisecondsSinceEpoch ?? 0;

    int result;

    switch (this) {
      case PropertyMediaSort.displayOrder:
        result = (second.isCover ? 1 : 0).compareTo(first.isCover ? 1 : 0);

        if (result == 0) {
          result = first.sortOrder.compareTo(second.sortOrder);
        }

        break;

      case PropertyMediaSort.newest:
        result = secondDate.compareTo(firstDate);
        break;

      case PropertyMediaSort.oldest:
        result = firstDate.compareTo(secondDate);
        break;

      case PropertyMediaSort.largest:
        result = second.fileSize.compareTo(first.fileSize);
        break;

      case PropertyMediaSort.smallest:
        result = first.fileSize.compareTo(second.fileSize);
        break;

      case PropertyMediaSort.alphabetical:
        result = first.fileName.toLowerCase().compareTo(
          second.fileName.toLowerCase(),
        );
        break;
    }

    return result != 0 ? result : first.id.compareTo(second.id);
  }
}

class PropertyMediaQuery {
  final String search;

  final PropertyMediaFilter filter;

  final PropertyMediaSort sort;

  const PropertyMediaQuery({
    this.search = '',
    this.filter = PropertyMediaFilter.all,
    this.sort = PropertyMediaSort.displayOrder,
  });

  List<PropertyMedia> apply(List<PropertyMedia> items) {
    final query = search.trim().toLowerCase();

    final result = items.where((item) {
      if (!filter.matches(item)) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      return item.fileName.toLowerCase().contains(query) ||
          item.caption.toLowerCase().contains(query);
    }).toList();

    result.sort(sort.compare);

    return List.unmodifiable(result);
  }

  PropertyMediaQuery copyWith({
    String? search,
    PropertyMediaFilter? filter,
    PropertyMediaSort? sort,
  }) {
    return PropertyMediaQuery(
      search: search ?? this.search,
      filter: filter ?? this.filter,
      sort: sort ?? this.sort,
    );
  }
}
