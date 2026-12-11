import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/premium_tokens.dart';

class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final bool goldBorder;

  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.radius = 24,
    this.blur = 16,
    this.goldBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                PremiumTokens.ivory.withValues(alpha: 0.09),
                PremiumTokens.forest.withValues(alpha: 0.65),
              ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: goldBorder
                  ? PremiumTokens.gold.withValues(alpha: 0.55)
                  : PremiumTokens.ivory.withValues(alpha: 0.12),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}
