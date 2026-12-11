import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_background.dart';

class IntroScreen extends StatelessWidget {
  final VoidCallback onGetStarted;

  const IntroScreen({super.key, required this.onGetStarted});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 1000;

              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 56 : 22,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1500),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(isDesktop),

                        SizedBox(height: isDesktop ? 56 : 28),

                        if (isDesktop)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(flex: 5, child: _buildContent(true)),
                              const SizedBox(width: 56),
                              Expanded(flex: 6, child: _buildHero(true)),
                            ],
                          )
                        else ...[
                          _buildHero(false),
                          const SizedBox(height: 32),
                          _buildContent(false),
                        ],

                        const SizedBox(height: 48),

                        const Divider(),

                        const SizedBox(height: 32),

                        _buildFeatures(),

                        const SizedBox(height: 40),

                        _buildFooter(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDesktop) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: AppColors.emeraldGradient,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.gold),
          ),
          child: const Icon(
            Icons.home_work_outlined,
            color: AppColors.gold,
            size: 27,
          ),
        ),

        const SizedBox(width: 12),

        Text(
          'VRent',
          style: AppTheme.editorial(
            fontSize: 34,
            color: AppColors.champagne,
            fontWeight: FontWeight.w700,
          ),
        ),

        const Spacer(),

        if (isDesktop) ...[
          Text('DISCOVER. CONNECT. BELONG.', style: AppTheme.eyebrow()),
          const SizedBox(width: 32),
        ],

        OutlinedButton(onPressed: onGetStarted, child: const Text('Sign in')),
      ],
    ).animate().fadeIn(duration: 500.ms);
  }

  Widget _buildContent(bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 32, height: 1, color: AppColors.gold),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'A NEW STANDARD OF LIVING',
                style: AppTheme.eyebrow(),
              ),
            ),
          ],
        ).animate().fadeIn(duration: 500.ms),

        const SizedBox(height: 24),

        Text(
              'More than\na room.',
              style: AppTheme.editorial(
                fontSize: isDesktop ? 76 : 48,
                fontWeight: FontWeight.w500,
              ),
            )
            .animate()
            .fadeIn(delay: 100.ms, duration: 600.ms)
            .slideY(begin: 0.12, end: 0, duration: 600.ms),

        const SizedBox(height: 4),

        Text(
              'A place to belong.',
              style: AppTheme.editorial(
                fontSize: isDesktop ? 58 : 38,
                color: AppColors.champagne,
              ).copyWith(fontStyle: FontStyle.italic),
            )
            .animate()
            .fadeIn(delay: 200.ms, duration: 600.ms)
            .slideY(begin: 0.12, end: 0, duration: 600.ms),

        const SizedBox(height: 28),

        const Text(
          'Discover thoughtfully selected boarding houses, '
          'private rooms, and comfortable living spaces '
          'that fit your lifestyle, location, and budget.',
          style: TextStyle(color: AppColors.sage, fontSize: 16, height: 1.8),
        ).animate().fadeIn(delay: 300.ms, duration: 600.ms),

        const SizedBox(height: 32),

        SizedBox(
          width: isDesktop ? 280 : double.infinity,
          child: PremiumButton(
            label: 'Get Started',
            icon: Icons.arrow_outward_rounded,
            onPressed: onGetStarted,
          ),
        ).animate().fadeIn(delay: 400.ms, duration: 600.ms),

        const SizedBox(height: 24),

        const Wrap(
          spacing: 18,
          runSpacing: 12,
          children: [
            _TrustLabel(
              icon: Icons.location_on_outlined,
              label: 'Local properties',
            ),
            _TrustLabel(
              icon: Icons.verified_user_outlined,
              label: 'Owner verification',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHero(bool isDesktop) {
    return SizedBox(
          height: isDesktop ? 590 : 340,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.35),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44000000),
                      blurRadius: 40,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: Image.asset(
                    'assets/images/hero.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        decoration: const BoxDecoration(
                          gradient: AppColors.emeraldGradient,
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.apartment_rounded,
                            size: 120,
                            color: AppColors.gold,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x11000000),
                          Colors.transparent,
                          Color(0xCC04130F),
                        ],
                        stops: [0, 0.45, 1],
                      ),
                    ),
                  ),
                ),
              ),

              Positioned(
                top: 20,
                left: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    'THE LIVING COLLECTION',
                    style: AppTheme.eyebrow(),
                  ),
                ),
              ),

              Positioned(
                bottom: 26,
                left: 26,
                right: 26,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: AppColors.gold,
                      size: 25,
                    ),

                    const SizedBox(height: 10),

                    Text(
                      'Live somewhere\nthat feels like you.',
                      style: AppTheme.editorial(fontSize: isDesktop ? 38 : 28),
                    ),

                    const SizedBox(height: 10),

                    const Text(
                      'Thoughtful spaces. Meaningful connections.',
                      style: TextStyle(
                        color: AppColors.champagne,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 800.ms)
        .scale(
          begin: const Offset(0.97, 0.97),
          end: const Offset(1, 1),
          duration: 800.ms,
          curve: Curves.easeOutCubic,
        );
  }

  Widget _buildFeatures() {
    const features = [
      _FeatureCard(
        number: '01',
        icon: Icons.apartment_outlined,
        title: 'Discover spaces',
        description:
            'Explore boarding houses and private rooms '
            'that match your needs and budget.',
      ),
      _FeatureCard(
        number: '02',
        icon: Icons.view_in_ar_outlined,
        title: 'Explore virtually',
        description:
            'Experience room layouts and property '
            'details before making a decision.',
      ),
      _FeatureCard(
        number: '03',
        icon: Icons.verified_user_outlined,
        title: 'Rent confidently',
        description:
            'Connect with property owners through '
            'a platform designed for trust.',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('THE VRENT EXPERIENCE', style: AppTheme.eyebrow()),

            const SizedBox(height: 12),

            Text(
              'Designed around you.',
              style: AppTheme.editorial(fontSize: wide ? 38 : 30),
            ),

            const SizedBox(height: 24),

            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int index = 0; index < features.length; index++) ...[
                    if (index != 0) const SizedBox(width: 18),
                    Expanded(child: features[index]),
                  ],
                ],
              )
            else
              Column(
                children: [
                  for (final feature in features)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: feature,
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildFooter() {
    return Column(
      children: [
        const Divider(),

        const SizedBox(height: 24),

        Center(
          child: Text(
            'VRent',
            style: AppTheme.editorial(fontSize: 28, color: AppColors.gold),
          ),
        ),

        const SizedBox(height: 8),

        const Center(
          child: Text(
            'Boarding House & Room Rental Platform',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.sage, fontSize: 12),
          ),
        ),

        const SizedBox(height: 14),

        Center(
          child: Text(
            'DISCOVER · CONNECT · BELONG',
            style: AppTheme.eyebrow(color: AppColors.muted),
          ),
        ),

        const SizedBox(height: 12),
      ],
    );
  }
}

class _TrustLabel extends StatelessWidget {
  final IconData icon;
  final String label;

  const _TrustLabel({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.gold),

        const SizedBox(width: 7),

        Text(
          label,
          style: const TextStyle(color: AppColors.sage, fontSize: 12),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final String number;
  final IconData icon;
  final String title;
  final String description;

  const _FeatureCard({
    required this.number,
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.elevated.withValues(alpha: 0.8),
            AppColors.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Icon(icon, color: AppColors.gold, size: 28),
              ),

              const Spacer(),

              Text(
                number,
                style: AppTheme.editorial(
                  fontSize: 34,
                  color: AppColors.gold.withValues(alpha: 0.35),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          Text(title, style: AppTheme.editorial(fontSize: 25)),

          const SizedBox(height: 12),

          Text(
            description,
            style: const TextStyle(
              color: AppColors.sage,
              fontSize: 13,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }
}
