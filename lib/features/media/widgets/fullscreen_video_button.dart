import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../screens/fullscreen_video_screen.dart';

class FullscreenVideoButton extends StatelessWidget {
  final PropertyMedia media;
  final String propertyTitle;
  final Future<void> Function()? beforeOpen;

  const FullscreenVideoButton({
    super.key,
    required this.media,
    this.propertyTitle = 'Property Walkthrough',
    this.beforeOpen,
  });

  static const Color _midnight = Color(0xFF081F19);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);

  Future<void> _open(BuildContext context) async {
    if (!media.isReady || !media.isVideo) {
      return;
    }

    await beforeOpen?.call();

    if (!context.mounted) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) =>
            FullscreenVideoScreen(media: media, propertyTitle: propertyTitle),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!media.isReady || !media.isVideo) {
      return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: _midnight.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: _gold.withValues(alpha: 0.5)),
      ),

      child: IconButton(
        tooltip: 'Open fullscreen video',

        onPressed: () => _open(context),

        icon: const Icon(Icons.fullscreen_rounded, color: _ivory, size: 25),
      ),
    );
  }
}
