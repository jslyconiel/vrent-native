import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../screens/fullscreen_panorama_screen.dart';

class FullscreenPanoramaButton extends StatelessWidget {
  final PropertyMedia media;
  final String propertyTitle;

  const FullscreenPanoramaButton({
    super.key,
    required this.media,
    this.propertyTitle = 'Property virtual tour',
  });

  bool get _canOpen => media.isPanorama && media.isReady;

  Future<void> _openFullscreen(BuildContext context) async {
    if (!_canOpen) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullscreenPanoramaScreen(
          media: media,
          propertyTitle: propertyTitle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_canOpen) {
      return const SizedBox.shrink();
    }

    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),

      child: IconButton(
        tooltip: 'Open fullscreen virtual tour',

        onPressed: () => _openFullscreen(context),

        icon: const Icon(Icons.fullscreen, color: Color(0xFFF5F1E8), size: 24),
      ),
    );
  }
}
