import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import 'premium_button.dart';

class PremiumEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  const PremiumEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.emeraldGradient,
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.gold.withValues(alpha: 0.08),
                          blurRadius: 40,
                        ),
                      ],
                    ),
                    child: Icon(icon, size: 48, color: AppColors.gold),
                  )
                  .animate()
                  .fadeIn(duration: 500.ms)
                  .scale(
                    begin: const Offset(0.85, 0.85),
                    end: const Offset(1, 1),
                    duration: 500.ms,
                    curve: Curves.easeOutCubic,
                  ),

              const SizedBox(height: 30),

              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTheme.editorial(fontSize: 30),
              ).animate().fadeIn(delay: 150.ms, duration: 450.ms),

              const SizedBox(height: 14),

              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.sage,
                  fontSize: 14,
                  height: 1.7,
                ),
              ).animate().fadeIn(delay: 250.ms, duration: 450.ms),

              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 28),
                PremiumButton(
                  label: actionLabel!,
                  icon: Icons.arrow_forward,
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
