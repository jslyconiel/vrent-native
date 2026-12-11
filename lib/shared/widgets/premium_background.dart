import 'package:material_ui/material_ui.dart';

import '../../core/theme/premium_tokens.dart';

class PremiumBackground extends StatelessWidget {
  final Widget child;

  const PremiumBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: PremiumTokens.backgroundGradient,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -180,
            right: -150,
            child: IgnorePointer(child: _glow(450, PremiumTokens.emerald)),
          ),
          Positioned(
            bottom: -180,
            left: -150,
            child: IgnorePointer(child: _glow(400, PremiumTokens.gold)),
          ),
          child,
        ],
      ),
    );
  }

  Widget _glow(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}
