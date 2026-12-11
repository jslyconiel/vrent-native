import 'package:material_ui/material_ui.dart';

import '../models/panorama_view_state.dart';

class PanoramaNavigationControls extends StatelessWidget {
  final PanoramaViewState viewState;

  final VoidCallback? onRotateLeft;
  final VoidCallback? onRotateRight;
  final VoidCallback? onLookUp;
  final VoidCallback? onLookDown;
  final VoidCallback? onZoomIn;
  final VoidCallback? onZoomOut;
  final VoidCallback? onReset;

  final bool enabled;

  const PanoramaNavigationControls({
    super.key,
    required this.viewState,
    this.onRotateLeft,
    this.onRotateRight,
    this.onLookUp,
    this.onLookDown,
    this.onZoomIn,
    this.onZoomOut,
    this.onReset,
    this.enabled = true,
  });

  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),

      child: Column(
        children: [
          _buildHeader(),

          const SizedBox(height: 20),

          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 480) {
                return Column(
                  children: [
                    _buildDirectionalControls(),

                    const SizedBox(height: 20),

                    _buildZoomControls(),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,

                children: [_buildDirectionalControls(), _buildZoomControls()],
              );
            },
          ),

          const SizedBox(height: 16),

          const Divider(color: _border),

          const SizedBox(height: 8),

          OutlinedButton.icon(
            onPressed: enabled ? onReset : null,

            style: OutlinedButton.styleFrom(
              foregroundColor: _gold,

              side: const BorderSide(color: _border),
            ),

            icon: const Icon(Icons.refresh, size: 18),

            label: const Text('Reset viewing angle'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const Icon(Icons.explore_outlined, color: _gold, size: 24),

        const SizedBox(width: 10),

        const Expanded(
          child: Text(
            'Viewing controls',

            style: TextStyle(
              color: _ivory,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        Text(
          viewState.formattedHeading,

          style: const TextStyle(
            color: _gold,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildDirectionalControls() {
    return Column(
      children: [
        _controlButton(
          icon: Icons.keyboard_arrow_up,
          tooltip: 'Look up',
          onPressed: onLookUp,
        ),

        const SizedBox(height: 8),

        Row(
          mainAxisSize: MainAxisSize.min,

          children: [
            _controlButton(
              icon: Icons.keyboard_arrow_left,
              tooltip: 'Rotate left',
              onPressed: onRotateLeft,
            ),

            const SizedBox(width: 10),

            _buildDirectionIndicator(),

            const SizedBox(width: 10),

            _controlButton(
              icon: Icons.keyboard_arrow_right,
              tooltip: 'Rotate right',
              onPressed: onRotateRight,
            ),
          ],
        ),

        const SizedBox(height: 8),

        _controlButton(
          icon: Icons.keyboard_arrow_down,
          tooltip: 'Look down',
          onPressed: onLookDown,
        ),

        const SizedBox(height: 12),

        Text(
          viewState.direction,

          style: const TextStyle(color: _sage, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildDirectionIndicator() {
    return Container(
      width: 64,
      height: 64,

      decoration: BoxDecoration(
        color: _midnight,
        shape: BoxShape.circle,
        border: Border.all(color: _gold),
      ),

      child: Center(
        child: Transform.rotate(
          angle: viewState.heading * 3.141592653589793 / 180,

          child: const Icon(Icons.navigation, color: _gold, size: 28),
        ),
      ),
    );
  }

  Widget _buildZoomControls() {
    return Column(
      children: [
        const Text(
          'ZOOM',

          style: TextStyle(color: _sage, fontSize: 10, letterSpacing: 1.5),
        ),

        const SizedBox(height: 12),

        Row(
          mainAxisSize: MainAxisSize.min,

          children: [
            _controlButton(
              icon: Icons.remove,
              tooltip: 'Zoom out',

              onPressed: viewState.canZoomOut ? onZoomOut : null,
            ),

            const SizedBox(width: 14),

            Text(
              viewState.formattedZoom,

              style: const TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(width: 14),

            _controlButton(
              icon: Icons.add,
              tooltip: 'Zoom in',

              onPressed: viewState.canZoomIn ? onZoomIn : null,
            ),
          ],
        ),

        const SizedBox(height: 12),

        SizedBox(
          width: 180,

          child: LinearProgressIndicator(
            value: ((viewState.zoom - 1) / 2).clamp(0.0, 1.0).toDouble(),

            color: _gold,
            backgroundColor: _border,
            minHeight: 5,
          ),
        ),
      ],
    );
  }

  Widget _controlButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return Material(
      color: _midnight,
      borderRadius: BorderRadius.circular(12),

      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),

        child: IconButton(
          tooltip: tooltip,

          onPressed: enabled ? onPressed : null,

          icon: Icon(icon, size: 25),

          color: _gold,
          disabledColor: _sage.withValues(alpha: 0.3),
        ),
      ),
    );
  }
}
