import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../services/media_api_service.dart';
import 'secure_video_player.dart';

class PropertyVideoGallery extends StatefulWidget {
  final List<PropertyMedia> videos;
  final String propertyTitle;

  const PropertyVideoGallery({
    super.key,
    required this.videos,
    this.propertyTitle = 'Property walkthrough',
  });

  @override
  State<PropertyVideoGallery> createState() => _PropertyVideoGalleryState();
}

class _PropertyVideoGalleryState extends State<PropertyVideoGallery> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final MediaApiService _api = MediaApiService();

  String? _selectedMediaId;

  List<PropertyMedia> get _videos => widget.videos
      .where((media) => media.isVideo && media.isReady)
      .toList(growable: false);

  PropertyMedia? get _selectedVideo {
    final videos = _videos;

    if (videos.isEmpty) {
      return null;
    }

    for (final video in videos) {
      if (video.id == _selectedMediaId) {
        return video;
      }
    }

    return videos.first;
  }

  @override
  void didUpdateWidget(covariant PropertyVideoGallery oldWidget) {
    super.didUpdateWidget(oldWidget);

    final exists = _videos.any((video) => video.id == _selectedMediaId);

    if (!exists) {
      _selectedMediaId = null;
    }
  }

  void _selectVideo(PropertyMedia video) {
    if (_selectedVideo?.id == video.id) {
      return;
    }

    setState(() {
      _selectedMediaId = video.id;
    });
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedVideo;

    if (selected == null) {
      return _buildEmptyState();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),

        const SizedBox(height: 16),

        _buildPlayer(selected),

        const SizedBox(height: 16),

        _buildVideoInformation(selected),

        if (_videos.length > 1) ...[
          const SizedBox(height: 24),

          const Text(
            'More walkthroughs',
            style: TextStyle(
              color: _ivory,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 12),

          for (var index = 0; index < _videos.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildVideoItem(_videos[index], index),
            ),
        ],

        const SizedBox(height: 16),

        _buildSecurityNotice(),
      ],
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'EXPLORE THE PROPERTY',
          style: TextStyle(
            color: _gold,
            fontSize: 10,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Video walkthroughs',
          style: TextStyle(
            color: _ivory,
            fontSize: 24,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'Explore ${widget.propertyTitle} '
          'through property video tours.',
          style: const TextStyle(color: _sage, fontSize: 13, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildPlayer(PropertyMedia video) {
    return Container(
      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),

      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),

        child: SecureVideoPlayer(
          key: ValueKey('${video.propertyId}/${video.id}'),
          media: video,
          api: _api,
          autoPlay: false,
          showFullscreenButton: true,
        ),
      ),
    );
  }

  Widget _buildVideoInformation(PropertyMedia video) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.play_circle_outline, color: _gold, size: 22),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Property video tour',
                  style: TextStyle(
                    color: _ivory,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 8,
            runSpacing: 8,

            children: [
              _buildChip(Icons.timer_outlined, video.formattedDuration),

              _buildChip(Icons.storage_outlined, video.formattedFileSize),

              if (video.hasDimensions)
                _buildChip(
                  Icons.high_quality_outlined,
                  '${video.width} × ${video.height}',
                ),

              _buildChip(Icons.movie_outlined, 'Video'),
            ],
          ),

          if (video.caption.trim().isNotEmpty) ...[
            const SizedBox(height: 16),

            const Divider(color: _border),

            const SizedBox(height: 8),

            Text(
              video.caption,
              style: const TextStyle(color: _sage, fontSize: 13, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),

      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _gold, size: 15),

          const SizedBox(width: 6),

          Text(label, style: const TextStyle(color: _ivory, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildVideoItem(PropertyMedia video, int index) {
    final selected = _selectedVideo?.id == video.id;

    return Material(
      color: selected ? _gold.withValues(alpha: 0.08) : _forest,

      borderRadius: BorderRadius.circular(16),

      child: InkWell(
        borderRadius: BorderRadius.circular(16),

        onTap: () => _selectVideo(video),

        child: Container(
          padding: const EdgeInsets.all(14),

          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),

            border: Border.all(color: selected ? _gold : _border),
          ),

          child: Row(
            children: [
              Container(
                width: 76,
                height: 54,

                decoration: BoxDecoration(
                  color: _midnight,
                  borderRadius: BorderRadius.circular(10),
                ),

                child: Icon(
                  selected ? Icons.play_circle_fill : Icons.play_circle_outline,
                  color: _gold,
                  size: 30,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Walkthrough ${index + 1}',

                      style: const TextStyle(
                        color: _ivory,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      video.caption.trim().isEmpty
                          ? video.formattedDuration
                          : video.caption,

                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(color: _sage, fontSize: 12),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Icon(
                selected ? Icons.check_circle : Icons.chevron_right,
                color: selected ? _gold : _sage,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),

      child: const Column(
        children: [
          Icon(Icons.video_library_outlined, color: _gold, size: 46),

          SizedBox(height: 16),

          Text(
            'No video walkthroughs yet',
            style: TextStyle(
              color: _ivory,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'The property owner has not published '
            'any video walkthroughs yet.',

            textAlign: TextAlign.center,

            style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityNotice() {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),

      child: const Row(
        children: [
          Icon(Icons.shield_outlined, color: _gold, size: 20),

          SizedBox(width: 10),

          Expanded(
            child: Text(
              'Property videos are delivered through '
              'authorized media viewing links.',

              style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
