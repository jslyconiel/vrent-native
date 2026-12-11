import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../models/property_media_collection.dart';
import '../repositories/property_media_repository.dart';

import 'property_cover_image.dart';
import 'property_media_count_badge.dart';

class RenterPropertyMedia extends StatefulWidget {
  final String propertyId;
  final String fallbackImageUrl;
  final double height;
  final double borderRadius;

  const RenterPropertyMedia({
    super.key,
    required this.propertyId,
    this.fallbackImageUrl = '',
    this.height = 210,
    this.borderRadius = 18,
  });

  @override
  State<RenterPropertyMedia> createState() => _RenterPropertyMediaState();
}

class _RenterPropertyMediaState extends State<RenterPropertyMedia> {
  final _repository = PropertyMediaRepository();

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
  void didUpdateWidget(covariant RenterPropertyMedia oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.propertyId != widget.propertyId) {
      _initializeStream();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),

      child: SizedBox(
        height: widget.height,
        width: double.infinity,

        child: Stack(
          fit: StackFit.expand,

          children: [
            PropertyCoverImage(
              key: ValueKey(widget.propertyId),
              propertyId: widget.propertyId,
              fallbackImageUrl: widget.fallbackImageUrl,
              height: widget.height,
              borderRadius: 0,
            ),

            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 75,

              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,

                      colors: [Colors.transparent, Color(0xB3081F19)],
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              left: 12,
              right: 12,
              bottom: 12,

              child: StreamBuilder<List<PropertyMedia>>(
                key: ValueKey(widget.propertyId),
                stream: _stream,

                builder: (context, snapshot) {
                  if (snapshot.hasError ||
                      !snapshot.hasData ||
                      snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox.shrink();
                  }

                  final collection = PropertyMediaCollection(
                    items: snapshot.data!,
                  );

                  return Align(
                    alignment: Alignment.centerLeft,

                    child: PropertyMediaCountBadge(
                      photographs: collection.readyPhotographs.length,

                      videos: collection.readyVideos.length,

                      panoramas: collection.readyPanoramas.length,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
