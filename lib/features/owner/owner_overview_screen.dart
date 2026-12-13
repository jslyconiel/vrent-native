import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/room.dart';
import '../../repositories/owner_repository.dart';

import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_stat_card.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_empty_state.dart';

import 'property_form_screen.dart';

class OwnerOverviewScreen extends StatefulWidget {
  final AppUser user;
  final VoidCallback onProperties;
  final VoidCallback onApplicants;
  final VoidCallback onMessages;

  const OwnerOverviewScreen({
    super.key,
    required this.user,
    required this.onProperties,
    required this.onApplicants,
    required this.onMessages,
  });

  @override
  State<OwnerOverviewScreen> createState() => _OwnerOverviewScreenState();
}

class _OwnerOverviewScreenState extends State<OwnerOverviewScreen> {
  final _repository = OwnerRepository();

  late Stream<List<Room>> _properties;

  int _selectedSection = -1;

  bool get _canManage => widget.user.isVerified && !widget.user.isSuspended;

  @override
  void initState() {
    super.initState();

    _properties = _repository.watchProperties();
  }

  String get _firstName {
    final name = widget.user.fullName.trim();

    if (name.isEmpty) return 'Partner';

    return name.split(RegExp(r'\s+')).first;
  }

  void _reload() {
    setState(() {
      _properties = _repository.watchProperties();
    });
  }

  Future<void> _addProperty() async {
    if (!_canManage) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.user.isSuspended ? 'Your account is restricted.' : 'Please contact the administrator to verify your owner account.',
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PropertyFormScreen(user: widget.user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;

        return SingleChildScrollView(
          padding: EdgeInsets.all(wide ? 32 : 18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _welcomeBanner(wide),

                  const SizedBox(height: 24),

                  if (!_canManage) ...[
                    _verificationNotice(),
                    const SizedBox(height: 24),
                  ],

                  StreamBuilder<List<Room>>(
                    stream: _properties,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return PremiumEmptyState(
                          icon: Icons.cloud_off_outlined,
                          title: 'Unable to load portfolio.',
                          description:
                              'Check your connection and '
                              'try loading your properties again.',
                          actionLabel: 'Try again',
                          onAction: _reload,
                        );
                      }

                      if (!snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(40),
                          child: PremiumLoading(
                            message: 'Loading your portfolio...',
                          ),
                        );
                      }

                      return _buildPortfolio(snapshot.data!, wide);
                    },
                  ),

                  const SizedBox(height: 30),

                  _sectionTitle('YOUR WORKSPACE', 'Quick actions.'),

                  const SizedBox(height: 18),

                  _quickActions(),

                  const SizedBox(height: 36),

                  Text(
                    'VRENT · PARTNER COLLECTION',
                    textAlign: TextAlign.center,
                    style: AppTheme.eyebrow(color: AppColors.muted),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _welcomeBanner(bool wide) {
    return Container(
      padding: EdgeInsets.all(wide ? 36 : 24),
      decoration: BoxDecoration(
        gradient: AppColors.emeraldGradient,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 30,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'YOUR PROPERTY PORTFOLIO',
                  style: AppTheme.eyebrow(),
                ),
              ),
              const Icon(
                Icons.workspace_premium_outlined,
                color: AppColors.gold,
                size: 34,
              ),
            ],
          ),

          const SizedBox(height: 22),

          Text(
            'Welcome back,\n$_firstName.',
            style: AppTheme.editorial(fontSize: wide ? 48 : 36),
          ),

          const SizedBox(height: 14),

          const Text(
            'Manage your spaces. Grow your business.',
            style: TextStyle(
              color: AppColors.champagne,
              fontSize: 14,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 22),

          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                _canManage ? Icons.verified_rounded : Icons.pending_outlined,
                color: _canManage ? AppColors.success : AppColors.warning,
              ),
              Text(
                _canManage
                    ? 'Verified property owner'
                    : 'Property management restricted',
                style: TextStyle(
                  color: _canManage ? AppColors.success : AppColors.warning,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          PremiumButton(
            label: 'Add new property',
            icon: Icons.add_rounded,
            onPressed: _addProperty,
          ),
        ],
      ),
    );
  }

  Widget _verificationNotice() {
    return GlassPanel(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.warning, size: 30),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Owner verification required',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),

                const SizedBox(height: 8),

                Text(
                  widget.user.isSuspended
                      ? 'Your account is restricted.'
                      : 'Your account must be verified '
                            'before you can create or manage '
                            'property listings.',
                  style: const TextStyle(
                    color: AppColors.sage,
                    height: 1.6,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String eyebrow, String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(eyebrow, style: AppTheme.eyebrow()),

        const SizedBox(height: 10),

        Text(title, style: AppTheme.editorial(fontSize: 30)),
      ],
    );
  }

  Widget _buildPortfolio(List<Room> rooms, bool wide) {
    final published = rooms.where((room) => room.isPublished).length;

    final totalSlots = rooms.fold<int>(0, (sum, room) => sum + room.totalSlots);

    final availableSlots = rooms.fold<int>(
      0,
      (sum, room) => sum + room.slotsAvailable,
    );

    final occupiedSlots = (totalSlots - availableSlots)
        .clamp(0, totalSlots)
        .toInt();

    final occupancy = totalSlots == 0 ? 0.0 : occupiedSlots / totalSlots * 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('PERFORMANCE AT A GLANCE', 'Portfolio overview.'),

        const SizedBox(height: 20),

        _statistics(rooms.length, published, availableSlots, occupancy),

        const SizedBox(height: 26),

        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _occupancyChart(
                  totalSlots,
                  occupiedSlots,
                  availableSlots,
                  occupancy,
                ),
              ),

              const SizedBox(width: 20),

              Expanded(child: _listingSummary(rooms.length, published)),
            ],
          )
        else ...[
          _occupancyChart(totalSlots, occupiedSlots, availableSlots, occupancy),

          const SizedBox(height: 20),

          _listingSummary(rooms.length, published),
        ],

        const SizedBox(height: 30),

        _sectionTitle('PROPERTY MANAGEMENT', 'Your properties.'),

        const SizedBox(height: 18),

        if (rooms.isEmpty)
          PremiumEmptyState(
            icon: Icons.apartment_outlined,
            title: 'Build your portfolio.',
            description: 'Your property listings will appear here.',
            actionLabel: 'Add property',
            onAction: _addProperty,
          )
        else ...[
          ...rooms.take(5).map(_propertyTile),

          const SizedBox(height: 14),

          PremiumButton(
            label: 'Manage all properties',
            icon: Icons.arrow_forward_rounded,
            outlined: true,
            onPressed: widget.onProperties,
          ),
        ],
      ],
    );
  }

  Widget _statistics(
    int properties,
    int published,
    int available,
    double occupancy,
  ) {
    final items = [
      PremiumStatCard(
        title: 'Total properties',
        value: '$properties',
        icon: Icons.apartment_outlined,
        subtitle: 'Your portfolio',
      ),
      PremiumStatCard(
        title: 'Published listings',
        value: '$published',
        icon: Icons.public_rounded,
        subtitle: 'Visible to renters',
        accent: AppColors.success,
      ),
      PremiumStatCard(
        title: 'Available spaces',
        value: '$available',
        icon: Icons.meeting_room_outlined,
        subtitle: 'Listed availability',
        accent: AppColors.champagne,
      ),
      PremiumStatCard(
        title: 'Occupancy rate',
        value: '${occupancy.toStringAsFixed(1)}%',
        icon: Icons.analytics_outlined,
        subtitle: 'Based on slot counts',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 4
            : constraints.maxWidth >= 300
            ? 2
            : 1;

        const spacing = 14.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(width: width, child: item);
          }).toList(),
        );
      },
    );
  }

  Widget _occupancyChart(
    int total,
    int occupied,
    int available,
    double occupancy,
  ) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Portfolio occupancy', style: AppTheme.editorial(fontSize: 25)),

          const SizedBox(height: 8),

          const Text(
            'Current capacity across your properties.',
            style: TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const SizedBox(height: 24),

          SizedBox(
            height: 210,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    centerSpaceRadius: 67,
                    sectionsSpace: 3,
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        setState(() {
                          if (!event.isInterestedForInteractions ||
                              response?.touchedSection == null) {
                            _selectedSection = -1;
                          } else {
                            _selectedSection =
                                response!.touchedSection!.touchedSectionIndex;
                          }
                        });
                      },
                    ),
                    sections: total == 0
                        ? [
                            PieChartSectionData(
                              value: 1,
                              color: AppColors.border,
                              radius: 24,
                              showTitle: false,
                            ),
                          ]
                        : [
                            PieChartSectionData(
                              value: occupied.toDouble(),
                              color: AppColors.gold,
                              radius: _selectedSection == 0 ? 34 : 24,
                              showTitle: false,
                            ),
                            PieChartSectionData(
                              value: available.toDouble(),
                              color: AppColors.elevated,
                              radius: _selectedSection == 1 ? 34 : 24,
                              showTitle: false,
                            ),
                          ],
                  ),
                ),

                IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${occupancy.toStringAsFixed(0)}%',
                        style: AppTheme.editorial(
                          fontSize: 36,
                          color: AppColors.champagne,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text('OCCUPIED', style: AppTheme.eyebrow()),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          _legend('Occupied spaces', '$occupied', AppColors.gold),

          const SizedBox(height: 12),

          _legend('Available spaces', '$available', AppColors.elevated),

          const SizedBox(height: 16),

          const Divider(),

          const SizedBox(height: 12),

          _legend('Total capacity', '$total', AppColors.sage),
        ],
      ),
    );
  }

  Widget _legend(String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppColors.sage, fontSize: 13),
          ),
        ),

        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    );
  }

  Widget _listingSummary(int total, int published) {
    final drafts = total - published;

    final ratio = total == 0 ? 0.0 : published / total;

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Listing performance', style: AppTheme.editorial(fontSize: 25)),

          const SizedBox(height: 10),

          const Text(
            'Monitor the visibility of your listings.',
            style: TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const SizedBox(height: 30),

          Text(
            '${(ratio * 100).toStringAsFixed(0)}%',
            style: AppTheme.editorial(fontSize: 48, color: AppColors.champagne),
          ),

          const Text(
            'Published properties',
            style: TextStyle(color: AppColors.sage, fontSize: 13),
          ),

          const SizedBox(height: 24),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 12,
              backgroundColor: AppColors.elevated,
              valueColor: const AlwaysStoppedAnimation(AppColors.gold),
            ),
          ),

          const SizedBox(height: 28),

          _legend('Published', '$published', AppColors.success),

          const SizedBox(height: 16),

          _legend('Draft listings', '$drafts', AppColors.warning),

          const SizedBox(height: 20),

          const Divider(),

          const SizedBox(height: 12),

          _legend('Total listings', '$total', AppColors.gold),

          const SizedBox(height: 24),

          PremiumButton(
            label: 'View listings',
            outlined: true,
            icon: Icons.arrow_outward_rounded,
            onPressed: widget.onProperties,
          ),
        ],
      ),
    );
  }

  Widget _propertyTile(Room room) {
    final occupied = (room.totalSlots - room.slotsAvailable)
        .clamp(0, room.totalSlots)
        .toInt();

    final ratio = room.totalSlots == 0 ? 0.0 : occupied / room.totalSlots;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassPanel(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 70,
                    height: 70,
                    child: room.imageUrl.isEmpty
                        ? _propertyPlaceholder()
                        : Image.network(
                            room.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) {
                              return _propertyPlaceholder();
                            },
                          ),
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.editorial(fontSize: 20),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        room.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.sage,
                          fontSize: 12,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        room.isPublished ? 'Published' : 'Draft',
                        style: TextStyle(
                          color: room.isPublished
                              ? AppColors.success
                              : AppColors.warning,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Occupancy',
                    style: TextStyle(color: AppColors.sage, fontSize: 12),
                  ),
                ),

                Text(
                  '$occupied / ${room.totalSlots}',
                  style: const TextStyle(
                    color: AppColors.champagne,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: AppColors.elevated,
                valueColor: const AlwaysStoppedAnimation(AppColors.gold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _propertyPlaceholder() {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.emeraldGradient),
      child: const Icon(
        Icons.apartment_outlined,
        color: AppColors.gold,
        size: 30,
      ),
    );
  }

  Widget _quickActions() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 300
            ? 2
            : 1;

        const spacing = 14.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        final actions = [
          _actionCard(
            icon: Icons.add_business_outlined,
            title: 'Add property',
            description: 'Create a new listing',
            primary: true,
            onTap: _addProperty,
          ),
          _actionCard(
            icon: Icons.apartment_outlined,
            title: 'Manage listings',
            description: 'View your properties',
            onTap: widget.onProperties,
          ),
          _actionCard(
            icon: Icons.assignment_outlined,
            title: 'Applicants',
            description: 'Booking workspace',
            onTap: widget.onApplicants,
          ),
          _actionCard(
            icon: Icons.chat_bubble_outline,
            title: 'Messages',
            description: 'Communication workspace',
            onTap: widget.onMessages,
          ),
        ];

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: actions.map((action) {
            return SizedBox(width: width, child: action);
          }).toList(),
        );
      },
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback? onTap,
    bool primary = false,
  }) {
    final foreground = primary ? AppColors.background : AppColors.ivory;

    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: primary ? AppColors.gold : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  color: primary ? AppColors.background : AppColors.gold,
                  size: 30,
                ),

                const SizedBox(height: 18),

                Text(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  description,
                  style: TextStyle(
                    color: primary ? AppColors.background : AppColors.sage,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 16),

                Icon(
                  Icons.arrow_outward_rounded,
                  color: primary ? AppColors.background : AppColors.gold,
                  size: 19,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
