import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../services/media_api_service.dart';
import '../widgets/secure_panorama_viewer.dart';

class FullscreenPanoramaScreen extends StatefulWidget {
  final PropertyMedia media;
  final String propertyTitle;

  const FullscreenPanoramaScreen({
    super.key,
    required this.media,
    this.propertyTitle = 'Property virtual tour',
  });

  @override
  State<FullscreenPanoramaScreen> createState() =>
      _FullscreenPanoramaScreenState();
}

class _FullscreenPanoramaScreenState extends State<FullscreenPanoramaScreen> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final MediaApiService _api = MediaApiService();

  bool _showInformation = false;

  bool get _canDisplay => widget.media.isPanorama && widget.media.isReady;

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  void _toggleInformation() {
    setState(() {
      _showInformation = !_showInformation;
    });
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
          tooltip: 'Close virtual tour',

          onPressed: () {
            Navigator.of(context).pop();
          },

          icon: const Icon(Icons.close),
        ),

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const Text(
              '360° VIRTUAL TOUR',

              style: TextStyle(
                color: _gold,
                fontSize: 10,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              widget.propertyTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,

              style: const TextStyle(color: _ivory, fontSize: 16),
            ),
          ],
        ),

        actions: [
          IconButton(
            tooltip: _showInformation ? 'Hide information' : 'Show information',

            onPressed: _toggleInformation,

            icon: Icon(
              _showInformation ? Icons.info : Icons.info_outline,

              color: _gold,
            ),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: SafeArea(
        child: !_canDisplay
            ? _buildUnavailable()
            : LayoutBuilder(
                builder: (context, constraints) {
                  final landscape =
                      constraints.maxWidth > constraints.maxHeight;

                  final viewerHeight =
                      (constraints.maxHeight - (landscape ? 130 : 180))
                          .clamp(220.0, 1200.0)
                          .toDouble();

                  return SingleChildScrollView(
                    padding: EdgeInsets.all(landscape ? 12 : 16),

                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1600),

                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,

                          children: [
                            SecurePanoramaViewer(
                              key: ValueKey(
                                '${widget.media.propertyId}/'
                                '${widget.media.id}/fullscreen',
                              ),
                              media: widget.media,
                              api: _api,
                              height: viewerHeight,
                              showInstructions: true,
                              showFullscreenButton: false,
                            ),

                            if (_showInformation) ...[
                              const SizedBox(height: 16),

                              _buildInformation(),
                            ],

                            if (!landscape) ...[
                              const SizedBox(height: 16),

                              _buildOrientationTip(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildInformation() {
    return Container(
      padding: const EdgeInsets.all(20),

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
              Icon(Icons.info_outline, color: _gold),

              SizedBox(width: 10),

              Text(
                'Panorama information',

                style: TextStyle(
                  color: _ivory,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          _informationRow('Media type', '360° panorama'),

          _informationRow('Projection', 'Equirectangular'),

          if (widget.media.hasDimensions)
            _informationRow(
              'Resolution',
              '${widget.media.width} × '
                  '${widget.media.height}',
            ),

          _informationRow('File size', widget.media.formattedFileSize),

          _informationRow('Access', 'Authorized viewing'),

          if (widget.media.caption.trim().isNotEmpty) ...[
            const Divider(color: _border),

            const SizedBox(height: 10),

            const Text(
              'ABOUT THIS SPACE',

              style: TextStyle(color: _gold, fontSize: 10, letterSpacing: 1.5),
            ),

            const SizedBox(height: 8),

            Text(
              widget.media.caption,

              style: const TextStyle(color: _ivory, fontSize: 14, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }

  Widget _informationRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),

      child: Row(
        children: [
          Expanded(
            child: Text(
              label,

              style: const TextStyle(color: _sage, fontSize: 13),
            ),
          ),

          const SizedBox(width: 12),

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
      ),
    );
  }

  Widget _buildOrientationTip() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: _gold.withValues(alpha: 0.2)),
      ),

      child: const Row(
        children: [
          Icon(Icons.screen_rotation_outlined, color: _gold, size: 26),

          SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'Enjoy a wider view',

                  style: TextStyle(
                    color: _ivory,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                SizedBox(height: 5),

                Text(
                  'Rotate your device to landscape '
                  'for a wider virtual tour experience.',

                  style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnavailable() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.panorama_outlined, color: _gold, size: 64),

            const SizedBox(height: 20),

            const Text(
              'Virtual tour unavailable',

              style: TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'This panorama is not currently '
              'available for viewing.',

              textAlign: TextAlign.center,

              style: TextStyle(color: _sage, fontSize: 14, height: 1.5),
            ),

            const SizedBox(height: 24),

            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
              },

              style: OutlinedButton.styleFrom(
                foregroundColor: _gold,
                side: const BorderSide(color: _gold),
              ),

              icon: const Icon(Icons.arrow_back),

              label: const Text('Return to property'),
            ),
          ],
        ),
      ),
    );
  }
}
