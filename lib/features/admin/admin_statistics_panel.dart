import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../core/theme/app_theme.dart';
import '../../models/admin_statistics.dart';
import '../../repositories/admin_repository.dart';

import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_stat_card.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_loading.dart';

class AdminStatisticsPanel extends StatefulWidget {
  const AdminStatisticsPanel({super.key});

  @override
  State<AdminStatisticsPanel> createState() => _AdminStatisticsPanelState();
}

class _AdminStatisticsPanelState extends State<AdminStatisticsPanel> {
  final _repository = AdminRepository();

  late Future<AdminStatistics> _statistics;

  @override
  void initState() {
    super.initState();

    _statistics = _repository.getStatistics();
  }

  void _refresh() {
    setState(() {
      _statistics = _repository.getStatistics();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminStatistics>(
      future: _statistics,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: PremiumLoading(message: 'Retrieving platform statistics...'),
          );
        }

        if (snapshot.hasError) {
          return _errorPanel();
        }

        final statistics = snapshot.data;

        if (statistics == null) {
          return _errorPanel();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),

            const SizedBox(height: 24),

            _statCards(statistics),

            const SizedBox(height: 24),

            _analytics(statistics),

            const SizedBox(height: 24),

            _occupancy(statistics),
          ],
        );
      },
    );
  }

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PLATFORM INTELLIGENCE', style: AppTheme.eyebrow()),
              const SizedBox(height: 10),
              Text(
                'Platform performance.',
                style: AppTheme.editorial(fontSize: 30),
              ),
              const SizedBox(height: 8),
              const Text(
                'Statistics retrieved from Firestore.',
                style: TextStyle(color: AppColors.sage),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Refresh statistics',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded, color: AppColors.gold),
        ),
      ],
    );
  }

  Widget _errorPanel() {
    return GlassPanel(
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            color: AppColors.warning,
            size: 48,
          ),
          const SizedBox(height: 18),
          Text(
            'Statistics unavailable',
            style: AppTheme.editorial(fontSize: 28),
          ),
          const SizedBox(height: 12),
          const Text(
            'Check your internet connection, '
            'administrator account, and '
            'Firestore security rules.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.sage, height: 1.6),
          ),
          const SizedBox(height: 20),
          PremiumButton(
            label: 'Try again',
            icon: Icons.refresh,
            onPressed: _refresh,
          ),
        ],
      ),
    );
  }

  Widget _statCards(AdminStatistics stats) {
    final cards = [
      PremiumStatCard(
        title: 'Registered users',
        value: '${stats.totalUsers}',
        icon: Icons.people_outline,
        subtitle: 'All platform accounts',
      ),
      PremiumStatCard(
        title: 'Verified owners',
        value: '${stats.verifiedOwners}',
        icon: Icons.verified_user_outlined,
        subtitle: 'Active verified partners',
        accent: AppColors.success,
      ),
      PremiumStatCard(
        title: 'Published listings',
        value: '${stats.publishedProperties}',
        icon: Icons.apartment_outlined,
        subtitle: 'Marketplace properties',
        accent: AppColors.champagne,
      ),
      PremiumStatCard(
        title: 'Pending owners',
        value: '${stats.pendingOwners}',
        icon: Icons.pending_actions_outlined,
        subtitle: 'Awaiting verification',
        accent: AppColors.warning,
      ),
      PremiumStatCard(
        title: 'Registered renters',
        value: '${stats.totalRenters}',
        icon: Icons.person_outline,
        subtitle: 'Renter accounts',
      ),
      PremiumStatCard(
        title: 'Suspended users',
        value: '${stats.suspendedUsers}',
        icon: Icons.block_outlined,
        subtitle: 'Restricted accounts',
        accent: AppColors.error,
      ),
      PremiumStatCard(
        title: 'Draft properties',
        value: '${stats.draftProperties}',
        icon: Icons.edit_note,
        subtitle: 'Unpublished listings',
        accent: AppColors.sage,
      ),
      PremiumStatCard(
        title: 'Available spaces',
        value: '${stats.availableSlots}',
        icon: Icons.bed_outlined,
        subtitle: 'Published property spaces',
        accent: AppColors.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100
            ? 4
            : constraints.maxWidth >= 650
            ? 3
            : constraints.maxWidth >= 300
            ? 2
            : 1;

        const spacing = 14.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map((card) => SizedBox(width: width, child: card))
              .toList(),
        );
      },
    );
  }

  Widget _analytics(AdminStatistics stats) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 850) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _accountChart(stats)),
              const SizedBox(width: 18),
              Expanded(child: _performancePanel(stats)),
            ],
          );
        }

        return Column(
          children: [
            _accountChart(stats),
            const SizedBox(height: 18),
            _performancePanel(stats),
          ],
        );
      },
    );
  }

  Widget _accountChart(AdminStatistics stats) {
    final sections = <PieChartSectionData>[];

    if (stats.totalUsers == 0) {
      sections.add(
        PieChartSectionData(
          value: 1,
          color: AppColors.border,
          radius: 25,
          showTitle: false,
        ),
      );
    } else {
      if (stats.totalRenters > 0) {
        sections.add(
          PieChartSectionData(
            value: stats.totalRenters.toDouble(),
            color: AppColors.gold,
            radius: 25,
            showTitle: false,
          ),
        );
      }

      if (stats.totalOwners > 0) {
        sections.add(
          PieChartSectionData(
            value: stats.totalOwners.toDouble(),
            color: AppColors.success,
            radius: 25,
            showTitle: false,
          ),
        );
      }

      if (stats.totalAdmins > 0) {
        sections.add(
          PieChartSectionData(
            value: stats.totalAdmins.toDouble(),
            color: AppColors.champagne,
            radius: 25,
            showTitle: false,
          ),
        );
      }
    }

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Account distribution', style: AppTheme.editorial(fontSize: 26)),
          const SizedBox(height: 8),
          const Text(
            'Registered users by account role',
            style: TextStyle(color: AppColors.sage),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 210,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sections: sections,
                    centerSpaceRadius: 58,
                    sectionsSpace: 3,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${stats.totalUsers}',
                      style: AppTheme.editorial(
                        fontSize: 32,
                        color: AppColors.gold,
                      ),
                    ),
                    const Text(
                      'Accounts',
                      style: TextStyle(color: AppColors.sage, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _legend('Renters', stats.totalRenters, AppColors.gold),
          const SizedBox(height: 12),
          _legend('Property owners', stats.totalOwners, AppColors.success),
          const SizedBox(height: 12),
          _legend('Administrators', stats.totalAdmins, AppColors.champagne),
        ],
      ),
    );
  }

  Widget _legend(String label, int value, Color color) {
    return Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label, style: const TextStyle(color: AppColors.sage)),
        ),
        Text('$value', style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _performancePanel(AdminStatistics stats) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Platform indicators', style: AppTheme.editorial(fontSize: 26)),
          const SizedBox(height: 10),
          const Text(
            'Verification and publication status',
            style: TextStyle(color: AppColors.sage),
          ),
          const SizedBox(height: 30),
          _progressIndicator(
            title: 'Owner verification',
            description:
                '${stats.verifiedOwners} of '
                '${stats.verifiedOwners + stats.pendingOwners}'
                ' active owners',
            percentage: stats.verificationRate,
            color: AppColors.gold,
          ),
          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 20),
          _progressIndicator(
            title: 'Property publication',
            description:
                '${stats.publishedProperties} of '
                '${stats.totalProperties} properties',
            percentage: stats.publicationRate,
            color: AppColors.success,
          ),
        ],
      ),
    );
  }

  Widget _progressIndicator({
    required String title,
    required String description,
    required double percentage,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(
          '${percentage.toStringAsFixed(1)}%',
          style: AppTheme.editorial(fontSize: 38, color: color),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          style: const TextStyle(color: AppColors.sage, fontSize: 12),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: (percentage / 100).clamp(0.0, 1.0).toDouble(),
            minHeight: 9,
            backgroundColor: AppColors.border,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _occupancy(AdminStatistics stats) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rental capacity', style: AppTheme.editorial(fontSize: 28)),
          const SizedBox(height: 10),
          const Text(
            'Reported capacity across '
            'published properties.',
            style: TextStyle(color: AppColors.sage),
          ),
          const SizedBox(height: 24),
          _legend('Total spaces', stats.totalSlots, AppColors.champagne),
          const SizedBox(height: 16),
          _legend('Available spaces', stats.availableSlots, AppColors.success),
          const SizedBox(height: 16),
          _legend(
            'Reported occupied spaces',
            stats.occupiedSlots,
            AppColors.gold,
          ),
          const SizedBox(height: 24),
          _progressIndicator(
            title: 'Reported occupancy',
            description: 'Based on owner-reported availability',
            percentage: stats.occupancyRate,
            color: AppColors.gold,
          ),
        ],
      ),
    );
  }
}
