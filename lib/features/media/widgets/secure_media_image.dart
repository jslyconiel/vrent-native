import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../models/media_viewing_url.dart';
import '../services/media_api_service.dart';

class SecureMediaImage extends StatefulWidget {
  final PropertyMedia media;
  final MediaApiService api;
  final BoxFit fit;

  const SecureMediaImage({
    super.key,
    required this.media,
    required this.api,
    this.fit = BoxFit.cover,
  });

  @override
  State<SecureMediaImage> createState() => _SecureMediaImageState();
}

class _SecureMediaImageState extends State<SecureMediaImage> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _sage = Color(0xFFA9BFB1);

  late Future<MediaViewingUrl> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant SecureMediaImage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.media.id != widget.media.id ||
        oldWidget.media.propertyId != widget.media.propertyId ||
        oldWidget.media.objectKey != widget.media.objectKey ||
        oldWidget.media.status != widget.media.status ||
        oldWidget.api != widget.api) {
      _future = _load();
    }
  }

  Future<MediaViewingUrl> _load() async {
    if (!widget.media.isReady || widget.media.isVideo) {
      throw StateError('Image preview unavailable.');
    }

    return widget.api.getMediaViewingUrl(
      propertyId: widget.media.propertyId,
      mediaId: widget.media.id,
    );
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MediaViewingUrl>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _loading();
        }

        final viewing = snapshot.data;

        if (snapshot.hasError ||
            viewing == null ||
            viewing.isExpired ||
            !viewing.isImage) {
          return _errorPreview();
        }

        return Image.network(
          viewing.url.toString(),
          key: ValueKey(viewing.url.toString()),
          width: double.infinity,
          height: double.infinity,
          fit: widget.fit,
          loadingBuilder: (context, child, progress) {
            if (progress == null) {
              return child;
            }

            return _loading();
          },
          errorBuilder: (context, error, stackTrace) {
            return _errorPreview();
          },
        );
      },
    );
  }

  Widget _loading() {
    return const ColoredBox(
      color: _midnight,
      child: Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(color: _gold, strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _errorPreview() {
    return ColoredBox(
      color: _midnight,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.broken_image_outlined, color: _sage, size: 30),
            const SizedBox(height: 8),
            const Text(
              'Preview unavailable',
              style: TextStyle(color: _sage, fontSize: 11),
            ),
            TextButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh, size: 14, color: _gold),
              label: const Text(
                'Reload',
                style: TextStyle(color: _gold, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
