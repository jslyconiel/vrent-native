import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../models/property_media_collection.dart';

import '../repositories/property_media_repository.dart';

import '../services/media_api_service.dart';

import 'secure_media_image.dart';

class PropertyCoverImage extends StatefulWidget {
  final String propertyId;
  final String fallbackImageUrl;
  final double height;
  final double borderRadius;
  final BoxFit fit;

  const PropertyCoverImage({
    super.key,
    required this.propertyId,
    this.fallbackImageUrl = '',
    this.height = 200,
    this.borderRadius = 16,
    this.fit = BoxFit.cover,
  });

  @override
  State<PropertyCoverImage> createState() => _PropertyCoverImageState();
}

class _PropertyCoverImageState extends State<PropertyCoverImage> {
  final _repository = PropertyMediaRepository();

  final _api = MediaApiService();

  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _sage = Color(0xFFA9BFB1);

  late Stream<List<PropertyMedia>> _stream;

  @override
  void initState() {
    super.initState();

    _initializeStream();
  }

  void _initializeStream() {
    _stream = _repository.watchReadyMedia(widget.propertyId);
  }

  @override
  void didUpdateWidget(covariant PropertyCoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.propertyId != widget.propertyId) {
      _initializeStream();
    }
  }

  @override
  void dispose() {
    _api.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),

      child: SizedBox(
        height: widget.height,

        width: double.infinity,

        child: StreamBuilder<List<PropertyMedia>>(
          stream: _stream,

          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _placeholder();
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return _loading();
            }

            final collection = PropertyMediaCollection(
              items: snapshot.data ?? <PropertyMedia>[],
            );

            final cover = collection.coverPhotograph;

            if (cover != null) {
              return SecureMediaImage(
                key: ValueKey('${cover.propertyId}/${cover.id}'),

                media: cover,

                api: _api,

                fit: widget.fit,
              );
            }

            return _fallback();
          },
        ),
      ),
    );
  }

  Widget _fallback() {
    final url = Uri.tryParse(widget.fallbackImageUrl.trim());

    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      return _placeholder();
    }

    return Image.network(
      url.toString(),

      width: double.infinity,

      height: widget.height,

      fit: widget.fit,

      loadingBuilder: (context, child, progress) {
        if (progress == null) {
          return child;
        }

        return _loading();
      },

      errorBuilder: (context, error, stackTrace) {
        return _placeholder();
      },
    );
  }

  Widget _loading() {
    return const ColoredBox(
      color: _forest,

      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,

          child: CircularProgressIndicator(color: _gold, strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,

          end: Alignment.bottomRight,

          colors: [_forest, _midnight],
        ),
      ),

      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(Icons.apartment_rounded, color: _gold, size: 48),

            SizedBox(height: 12),

            Text(
              'V R E N T',

              style: TextStyle(
                color: _gold,
                fontSize: 15,
                letterSpacing: 4,
                fontWeight: FontWeight.w600,
              ),
            ),

            SizedBox(height: 6),

            Text(
              'Property photograph unavailable',

              style: TextStyle(color: _sage, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
