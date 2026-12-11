import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../screens/fullscreen_photo_viewer.dart';

class FullscreenGalleryButton extends StatelessWidget {
  final List<PropertyMedia> photographs;
  final int selectedIndex;
  final String propertyTitle;

  const FullscreenGalleryButton({
    super.key,
    required this.photographs,
    this.selectedIndex = 0,
    this.propertyTitle = 'Property Gallery',
  });

  static const Color _midnight = Color(0xFF081F19);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);

  Future<void> _openGallery(BuildContext context) async {
    if (photographs.isEmpty) {
      return;
    }

    final readyPhotographs = photographs
        .where((media) => media.isReady && media.isImage)
        .toList(growable: false);

    if (readyPhotographs.isEmpty) {
      return;
    }

    final originalIndex = selectedIndex
        .clamp(0, photographs.length - 1)
        .toInt();

    final selectedMedia = photographs[originalIndex];

    final matchingIndex = readyPhotographs.indexWhere(
      (media) =>
          media.id == selectedMedia.id &&
          media.propertyId == selectedMedia.propertyId,
    );

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => FullscreenPhotoViewer(
          photographs: readyPhotographs,
          initialIndex: matchingIndex < 0 ? 0 : matchingIndex,
          propertyTitle: propertyTitle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = photographs.any(
      (media) => media.isReady && media.isImage,
    );

    if (!available) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: _midnight.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _gold.withValues(alpha: 0.5)),
      ),

      child: IconButton(
        tooltip: 'Open fullscreen gallery',

        onPressed: () => _openGallery(context),

        icon: const Icon(Icons.fullscreen_rounded, color: _ivory, size: 25),
      ),
    );
  }
}
