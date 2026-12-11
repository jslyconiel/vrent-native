import 'property_media.dart';
import 'property_media_collection.dart';

enum PropertyMediaCategory { photographs, videos, panoramas }

extension PropertyMediaCategoryExtension on PropertyMediaCategory {
  String get label {
    switch (this) {
      case PropertyMediaCategory.photographs:
        return 'Photos';

      case PropertyMediaCategory.videos:
        return 'Videos';

      case PropertyMediaCategory.panoramas:
        return '360° Tours';
    }
  }

  String get title {
    switch (this) {
      case PropertyMediaCategory.photographs:
        return 'Property Photographs';

      case PropertyMediaCategory.videos:
        return 'Video Walkthroughs';

      case PropertyMediaCategory.panoramas:
        return '360° Virtual Tours';
    }
  }

  String get emptyMessage {
    switch (this) {
      case PropertyMediaCategory.photographs:
        return 'No property photographs available.';

      case PropertyMediaCategory.videos:
        return 'No video walkthroughs available.';

      case PropertyMediaCategory.panoramas:
        return 'No virtual tours available.';
    }
  }

  List<PropertyMedia> getItems(PropertyMediaCollection collection) {
    switch (this) {
      case PropertyMediaCategory.photographs:
        return collection.readyPhotographs;

      case PropertyMediaCategory.videos:
        return collection.readyVideos;

      case PropertyMediaCategory.panoramas:
        return collection.readyPanoramas;
    }
  }

  int count(PropertyMediaCollection collection) {
    return getItems(collection).length;
  }
}
