import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/theme/app_theme.dart';

class PremiumSkeleton extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const PremiumSkeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.surface,
      highlightColor: AppColors.elevated,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class PremiumPropertySkeleton extends StatelessWidget {
  const PremiumPropertySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PremiumSkeleton(width: double.infinity, height: 200, radius: 22),
          SizedBox(height: 20),
          PremiumSkeleton(width: 110, height: 14),
          SizedBox(height: 12),
          PremiumSkeleton(width: 220, height: 24),
          SizedBox(height: 10),
          PremiumSkeleton(width: 160, height: 14),
          SizedBox(height: 20),
          PremiumSkeleton(width: double.infinity, height: 42),
        ],
      ),
    );
  }
}

class PremiumLoading extends StatelessWidget {
  final String message;

  const PremiumLoading({
    super.key,
    this.message = 'Preparing your experience...',
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(
              color: AppColors.gold,
              strokeWidth: 2,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'VRent.',
            style: AppTheme.editorial(fontSize: 32, color: AppColors.gold),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.sage, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
