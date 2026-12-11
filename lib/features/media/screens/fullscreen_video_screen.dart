import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../services/media_api_service.dart';
import '../widgets/secure_video_player.dart';

class FullscreenVideoScreen extends StatefulWidget {
  final PropertyMedia media;
  final String propertyTitle;

  const FullscreenVideoScreen({
    super.key,
    required this.media,
    this.propertyTitle = 'Property Walkthrough',
  });

  @override
  State<FullscreenVideoScreen> createState() => _FullscreenVideoScreenState();
}

class _FullscreenVideoScreenState extends State<FullscreenVideoScreen> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final MediaApiService _api = MediaApiService();

  bool _showInformation = true;

  bool get _canPlay => widget.media.isVideo && widget.media.isReady;

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _midnight,

      appBar: AppBar(
        backgroundColor: _midnight,
        foregroundColor: _ivory,
        elevation: 0,

        leading: IconButton(
          tooltip: 'Close video walkthrough',
          onPressed: () => Navigator.of(context).pop(),

          icon: const Icon(Icons.close),
        ),

        title: Text(
          widget.propertyTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,

          style: const TextStyle(
            color: _ivory,
            fontSize: 17,
            fontWeight: FontWeight.w500,
          ),
        ),

        actions: [
          IconButton(
            tooltip: _showInformation
                ? 'Hide video information'
                : 'Show video information',

            onPressed: () {
              setState(() {
                _showInformation = !_showInformation;
              });
            },

            icon: Icon(
              _showInformation ? Icons.info_outline : Icons.info,

              color: _gold,
            ),
          ),
        ],
      ),

      body: SafeArea(child: _canPlay ? _buildContent() : _buildUnavailable()),
    );
  }

  Widget _buildContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final landscape = constraints.maxWidth > constraints.maxHeight;

        final playerWidth = landscape
            ? (constraints.maxHeight * 0.85 * 16 / 9)
                  .clamp(0.0, constraints.maxWidth)
                  .toDouble()
            : constraints.maxWidth;

        return SingleChildScrollView(
          padding: EdgeInsets.all(landscape ? 8 : 16),

          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: playerWidth),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  if (!landscape) ...[
                    _buildHeader(),

                    const SizedBox(height: 20),
                  ],

                  SecureVideoPlayer(
                    key: ValueKey(
                      '${widget.media.propertyId}/'
                      '${widget.media.id}',
                    ),

                    media: widget.media,
                    api: _api,
                    autoPlay: false,
                    showFullscreenButton: false,
                  ),

                  if (_showInformation) ...[
                    const SizedBox(height: 20),

                    _buildInformation(),
                  ],

                  if (!landscape) ...[
                    const SizedBox(height: 20),

                    _buildViewingTip(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        const Text(
          'IMMERSIVE PROPERTY EXPERIENCE',

          style: TextStyle(
            color: _gold,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.8,
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'Step inside your future home.',

          style: TextStyle(
            color: _ivory,
            fontSize: 28,
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'Explore the property at your own pace '
          'with an immersive video walkthrough.',

          style: TextStyle(color: _sage, fontSize: 14, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildInformation() {
    return Container(
      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Icon(Icons.videocam_outlined, color: _gold, size: 22),

              SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Walkthrough information',

                  style: TextStyle(
                    color: _ivory,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          _informationRow(
            icon: Icons.timer_outlined,
            label: 'Duration',
            value: widget.media.durationSeconds > 0
                ? widget.media.formattedDuration
                : 'Available during playback',
          ),

          const SizedBox(height: 14),

          _informationRow(
            icon: Icons.storage_outlined,
            label: 'File size',
            value: widget.media.formattedFileSize,
          ),

          const SizedBox(height: 14),

          _informationRow(
            icon: Icons.high_quality_outlined,
            label: 'Resolution',
            value: widget.media.hasDimensions
                ? '${widget.media.width} × '
                      '${widget.media.height}'
                : 'Original resolution',
          ),

          const SizedBox(height: 14),

          _informationRow(
            icon: Icons.movie_outlined,
            label: 'Media type',
            value: 'Video walkthrough',
          ),
        ],
      ),
    );
  }

  Widget _informationRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, color: _sage, size: 18),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            label,

            style: const TextStyle(color: _sage, fontSize: 13),
          ),
        ),

        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,

            style: const TextStyle(
              color: _ivory,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildViewingTip() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: _gold.withValues(alpha: 0.25)),
      ),

      child: const Row(
        children: [
          Icon(Icons.screen_rotation_outlined, color: _gold),

          SizedBox(width: 12),

          Expanded(
            child: Text(
              'Rotate your device for a wider '
              'viewing experience, if supported.',

              style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnavailable() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.videocam_off_outlined, color: _gold, size: 56),

            const SizedBox(height: 18),

            const Text(
              'Video unavailable',

              style: TextStyle(
                color: _ivory,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              'This walkthrough is not currently '
              'available for viewing.',

              textAlign: TextAlign.center,

              style: TextStyle(color: _sage, fontSize: 14),
            ),

            const SizedBox(height: 20),

            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(),

              icon: const Icon(Icons.arrow_back, color: _gold),

              label: const Text(
                'Return to property',

                style: TextStyle(color: _gold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
