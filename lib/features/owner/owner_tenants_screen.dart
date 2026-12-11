import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../core/config/booking_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/booking_request.dart';
import '../../repositories/booking_repository.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_background.dart';
import '../../shared/widgets/premium_button.dart';

class OwnerTenantsScreen extends StatefulWidget {
  final AppUser user;

  const OwnerTenantsScreen({super.key, required this.user});

  @override
  State<OwnerTenantsScreen> createState() => _OwnerTenantsScreenState();
}

class _OwnerTenantsScreenState extends State<OwnerTenantsScreen> {
  final BookingRepository _repository = BookingRepository();

  final TextEditingController _searchController = TextEditingController();

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 2,
  );

  late Stream<List<BookingRequest>> _stream;

  final Set<String> _processing = {};

  BookingStatus? _selectedStatus;

  String _searchQuery = '';

  bool get _canManage =>
      widget.user.role == UserRole.owner && !widget.user.isSuspended;

  @override
  void initState() {
    super.initState();
    _stream = _repository.watchOwnerBookings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // HELPERS
  // ==========================================

  String _date(DateTime? value) {
    if (value == null) return 'Not available';

    return DateFormat('MMM d, yyyy').format(value);
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return '?';

    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }

    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Color _statusColor(BookingStatus status) {
    return switch (status) {
      BookingStatus.approved => AppColors.gold,
      BookingStatus.active => AppColors.success,
      BookingStatus.completed => AppColors.sage,
      _ => AppColors.warning,
    };
  }

  String _statusLabel(BookingStatus status) {
    return switch (status) {
      BookingStatus.approved => 'Reserved',
      BookingStatus.active => 'Active tenant',
      BookingStatus.completed => 'Completed',
      _ => status.label,
    };
  }

  bool _isTenancy(BookingRequest booking) {
    return booking.isApproved || booking.isActive || booking.isCompleted;
  }

  int _remainingDays(BookingRequest booking) {
    return booking.estimatedEndDate.difference(BookingConfig.today).inDays;
  }

  double _rentalProgress(BookingRequest booking) {
    if (booking.isCompleted) return 1;
    if (booking.isApproved) return 0;

    final total = booking.estimatedEndDate
        .difference(booking.moveInDate)
        .inDays;

    if (total <= 0) return 0;

    final elapsed = BookingConfig.today.difference(booking.moveInDate).inDays;

    return (elapsed / total).clamp(0.0, 1.0).toDouble();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _refresh() {
    setState(() {
      _stream = _repository.watchOwnerBookings();
    });
  }

  // ==========================================
  // FILTER TENANTS
  // ==========================================

  List<BookingRequest> _filter(List<BookingRequest> bookings) {
    final query = _searchQuery.trim().toLowerCase();

    final result = bookings.where((booking) {
      final matchesStatus =
          _selectedStatus == null || booking.status == _selectedStatus;

      final searchable = [
        booking.renterName,
        booking.roomTitle,
        booking.roomLocation,
        booking.id,
      ].join(' ').toLowerCase();

      return matchesStatus && (query.isEmpty || searchable.contains(query));
    }).toList();

    result.sort((a, b) {
      return a.moveInDate.compareTo(b.moveInDate);
    });

    return result;
  }

  // ==========================================
  // TENANCY ACTIONS
  // ==========================================

  Future<void> _changeTenancy(
    BookingRequest booking, {
    required bool activate,
  }) async {
    if (!_canManage || _processing.contains(booking.id)) {
      return;
    }

    if (activate && !booking.canActivate) return;

    if (!activate && !booking.canComplete) return;

    if (activate && booking.moveInDate.isAfter(BookingConfig.today)) {
      _showMessage('The scheduled move-in date has not arrived.');
      return;
    }

    final earlyCompletion =
        !activate && BookingConfig.today.isBefore(booking.estimatedEndDate);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,

          title: Text(
            activate ? 'Confirm tenant move-in' : 'Complete tenancy?',
          ),

          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  booking.renterName,
                  style: AppTheme.editorial(fontSize: 26),
                ),

                const SizedBox(height: 8),

                Text(
                  booking.roomTitle,
                  style: const TextStyle(color: AppColors.sage),
                ),

                const SizedBox(height: 20),

                Text(
                  activate
                      ? 'Confirm that this renter has '
                            'moved into your property. '
                            'The reserved slot will remain '
                            'occupied.'
                      : 'Confirm that the renter has '
                            'vacated the property. One '
                            'rental slot will become '
                            'available again.',
                ),

                if (earlyCompletion) ...[
                  const SizedBox(height: 16),

                  const Text(
                    'Warning: The estimated rental '
                    'end date has not yet arrived. '
                    'Only continue if the tenancy '
                    'has actually ended.',
                    style: TextStyle(color: AppColors.warning, height: 1.5),
                  ),
                ],

                const SizedBox(height: 16),

                Text(
                  'Estimated end date: '
                  '${_date(booking.estimatedEndDate)}',
                  style: const TextStyle(color: AppColors.sage),
                ),
              ],
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: Text(
                activate ? 'Confirm move-in' : 'Complete tenancy',
                style: TextStyle(
                  color: activate ? AppColors.success : AppColors.warning,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true || _processing.contains(booking.id)) {
      return;
    }

    setState(() {
      _processing.add(booking.id);
    });

    try {
      if (activate) {
        await _repository.activateTenancy(booking.id);

        _showMessage('Tenant move-in confirmed successfully.');
      } else {
        await _repository.completeTenancy(booking.id);

        _showMessage('Tenancy completed. One slot is now available.');
      }
    } catch (error) {
      _showMessage(
        error is StateError
            ? error.message.toString()
            : 'Unable to update tenancy. '
                  'Check permissions and try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _processing.remove(booking.id);
        });
      }
    }
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: AppColors.background,

        foregroundColor: AppColors.gold,

        title: Text(
          'Tenant management',
          style: AppTheme.editorial(fontSize: 23),
        ),

        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: PremiumBackground(
        child: SafeArea(
          child: StreamBuilder<List<BookingRequest>>(
            stream: _stream,

            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _errorState();
              }

              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.gold),
                );
              }

              final tenants = snapshot.data!.where(_isTenancy).toList();

              final filtered = _filter(tenants);

              return RefreshIndicator(
                color: AppColors.gold,

                onRefresh: () async {
                  _refresh();
                },

                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),

                  padding: const EdgeInsets.all(20),

                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1400),

                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,

                        children: [
                          _header(),

                          const SizedBox(height: 26),

                          _statistics(tenants),

                          const SizedBox(height: 26),

                          _incomeSummary(tenants),

                          const SizedBox(height: 26),

                          _searchBar(),

                          const SizedBox(height: 16),

                          _filters(tenants),

                          const SizedBox(height: 24),

                          Text(
                            '${filtered.length} '
                            'tenancy record(s)',
                            style: const TextStyle(color: AppColors.sage),
                          ),

                          const SizedBox(height: 16),

                          if (filtered.isEmpty)
                            _emptyState(tenants.isEmpty)
                          else
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final columns = constraints.maxWidth >= 1100
                                    ? 3
                                    : constraints.maxWidth >= 720
                                    ? 2
                                    : 1;

                                const spacing = 18.0;

                                final width =
                                    (constraints.maxWidth -
                                        spacing * (columns - 1)) /
                                    columns;

                                return Wrap(
                                  spacing: spacing,
                                  runSpacing: spacing,

                                  children: [
                                    for (final booking in filtered)
                                      SizedBox(
                                        width: width,
                                        child: _tenantCard(booking),
                                      ),
                                  ],
                                );
                              },
                            ),

                          const SizedBox(height: 40),
                        ],
                      ),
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

  // ==========================================
  // HEADER
  // ==========================================

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text('PROPERTY OPERATIONS', style: AppTheme.eyebrow()),

        const SizedBox(height: 10),

        Text('Your tenants.', style: AppTheme.editorial(fontSize: 38)),

        const SizedBox(height: 12),

        const Text(
          'Manage reservations, confirm move-ins, '
          'monitor rental periods and maintain '
          'your tenancy records.',
          style: TextStyle(color: AppColors.sage, height: 1.6),
        ),
      ],
    );
  }

  // ==========================================
  // STATISTICS
  // ==========================================

  Widget _statistics(List<BookingRequest> tenants) {
    final reserved = tenants.where((booking) => booking.isApproved).length;

    final active = tenants.where((booking) => booking.isActive).length;

    final completed = tenants.where((booking) => booking.isCompleted).length;

    final endingSoon = tenants.where((booking) {
      final remaining = _remainingDays(booking);

      return booking.isActive && remaining >= 0 && remaining <= 30;
    }).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850 ? 4 : 2;

        const spacing = 12.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,

          children: [
            SizedBox(
              width: width,
              child: _statCard(
                'Reserved',
                reserved,
                Icons.event_available_outlined,
                AppColors.gold,
              ),
            ),

            SizedBox(
              width: width,
              child: _statCard(
                'Active tenants',
                active,
                Icons.groups_outlined,
                AppColors.success,
              ),
            ),

            SizedBox(
              width: width,
              child: _statCard(
                'Ending within 30 days',
                endingSoon,
                Icons.event_busy_outlined,
                AppColors.warning,
              ),
            ),

            SizedBox(
              width: width,
              child: _statCard(
                'Completed',
                completed,
                Icons.task_alt,
                AppColors.sage,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statCard(String label, int value, IconData icon, Color color) {
    return GlassPanel(
      padding: const EdgeInsets.all(18),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: color, size: 27),

          const SizedBox(height: 18),

          Text(
            value.toString(),
            style: AppTheme.editorial(fontSize: 34, color: color),
          ),

          const SizedBox(height: 6),

          Text(
            label,
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ESTIMATED RENTAL INCOME
  // ==========================================

  Widget _incomeSummary(List<BookingRequest> tenants) {
    final activeRent = tenants
        .where((booking) => booking.isActive)
        .fold<double>(0, (sum, booking) => sum + booking.monthlyRent);

    final reservedRent = tenants
        .where((booking) => booking.isApproved)
        .fold<double>(0, (sum, booking) => sum + booking.monthlyRent);

    return GlassPanel(
      goldBorder: true,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text('RENTAL PORTFOLIO', style: AppTheme.eyebrow()),

          const SizedBox(height: 16),

          const Text(
            'Estimated monthly active rent',
            style: TextStyle(color: AppColors.sage),
          ),

          const SizedBox(height: 10),

          Text(
            _currency.format(activeRent),
            style: AppTheme.editorial(fontSize: 36, color: AppColors.gold),
          ),

          const Divider(height: 36, color: AppColors.border),

          _info('Reserved monthly rent', _currency.format(reservedRent)),

          _info(
            'Potential combined monthly rent',
            _currency.format(activeRent + reservedRent),
          ),

          const SizedBox(height: 12),

          const Text(
            'Estimated base rent only. '
            'These amounts do not represent '
            'confirmed payments or collected income.',
            style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SEARCH AND FILTERS
  // ==========================================

  Widget _searchBar() {
    return TextField(
      controller: _searchController,

      onChanged: (value) {
        setState(() {
          _searchQuery = value;
        });
      },

      decoration: InputDecoration(
        hintText: 'Search tenants or properties...',

        prefixIcon: const Icon(Icons.search),

        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close),

                onPressed: () {
                  _searchController.clear();

                  setState(() {
                    _searchQuery = '';
                  });
                },
              ),
      ),
    );
  }

  Widget _filters(List<BookingRequest> tenants) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: Row(
        children: [
          _filterChip('All', null, tenants.length),

          for (final status in [
            BookingStatus.approved,
            BookingStatus.active,
            BookingStatus.completed,
          ])
            _filterChip(
              _statusLabel(status),
              status,
              tenants.where((booking) => booking.status == status).length,
            ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, BookingStatus? status, int count) {
    final selected = _selectedStatus == status;

    return Padding(
      padding: const EdgeInsets.only(right: 8),

      child: ChoiceChip(
        selected: selected,

        selectedColor: AppColors.gold,

        backgroundColor: AppColors.surface,

        showCheckmark: false,

        label: Text(
          '$label ($count)',

          style: TextStyle(
            color: selected ? AppColors.background : AppColors.sage,
          ),
        ),

        onSelected: (_) {
          setState(() {
            _selectedStatus = status;
          });
        },
      ),
    );
  }

  // ==========================================
  // TENANT CARD
  // ==========================================

  Widget _tenantCard(BookingRequest booking) {
    final color = _statusColor(booking.status);

    final processing = _processing.contains(booking.id);

    final progress = _rentalProgress(booking);

    final remaining = _remainingDays(booking);

    final canMoveIn = !booking.moveInDate.isAfter(BookingConfig.today);

    return GlassPanel(
      goldBorder: booking.isActive,

      padding: const EdgeInsets.all(20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Align(
            alignment: Alignment.centerLeft,

            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),

                borderRadius: BorderRadius.circular(30),

                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),

              child: Text(
                _statusLabel(booking.status),
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.elevated,

                child: Text(
                  _initials(booking.renterName),
                  style: AppTheme.editorial(
                    fontSize: 24,
                    color: AppColors.gold,
                  ),
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      booking.renterName,
                      style: AppTheme.editorial(fontSize: 24),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      booking.roomTitle,
                      style: const TextStyle(color: AppColors.sage),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Divider(height: 36, color: AppColors.border),

          _info('Monthly rent', _currency.format(booking.monthlyRent)),

          _info('Scheduled move-in', _date(booking.moveInDate)),

          _info('Estimated move-out', _date(booking.estimatedEndDate)),

          _info('Rental duration', '${booking.durationMonths} month(s)'),

          if (booking.activatedAt != null)
            _info('Actual activation', _date(booking.activatedAt)),

          if (booking.completedAt != null)
            _info('Completed on', _date(booking.completedAt)),

          const SizedBox(height: 20),

          Row(
            children: [
              const Expanded(
                child: Text(
                  'Scheduled rental progress',
                  style: TextStyle(color: AppColors.sage, fontSize: 12),
                ),
              ),

              Text(
                '${(progress * 100).round()}%',
                style: const TextStyle(
                  color: AppColors.gold,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),

            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.elevated,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),

          if (booking.isActive) ...[
            const SizedBox(height: 12),

            Text(
              remaining < 0
                  ? 'Estimated end date passed '
                        '${remaining.abs()} day(s) ago.'
                  : '$remaining day(s) until '
                        'estimated move-out.',

              style: TextStyle(
                color: remaining <= 30 ? AppColors.warning : AppColors.sage,

                fontSize: 12,
              ),
            ),
          ],

          if (booking.isApproved) ...[
            const SizedBox(height: 18),

            _notice(
              canMoveIn
                  ? 'Ready for move-in confirmation.'
                  : 'Waiting for scheduled move-in.',
              AppColors.gold,
            ),
          ],

          if (booking.isCompleted) ...[
            const SizedBox(height: 18),

            _notice(
              'Tenancy completed. '
              'Rental slot released.',
              AppColors.success,
            ),
          ],

          const SizedBox(height: 20),

          PremiumButton(
            label: 'View tenancy details',

            icon: Icons.visibility_outlined,

            outlined: true,

            onPressed: processing ? null : () => _showDetails(booking),
          ),

          if (booking.isApproved) ...[
            const SizedBox(height: 12),

            PremiumButton(
              label: 'Confirm move-in',

              icon: Icons.login_rounded,

              loading: processing,

              onPressed: processing || !_canManage || !canMoveIn
                  ? null
                  : () => _changeTenancy(booking, activate: true),
            ),
          ],

          if (booking.isActive) ...[
            const SizedBox(height: 12),

            PremiumButton(
              label: 'Complete tenancy',

              icon: Icons.task_alt,

              loading: processing,

              onPressed: processing || !_canManage
                  ? null
                  : () => _changeTenancy(booking, activate: false),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // INFORMATION ROW
  // ==========================================

  Widget _info(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),

      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.sage, fontSize: 12),
            ),
          ),

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,

              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice(String message, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),

      child: Row(
        children: [
          Icon(Icons.info_outline, color: color, size: 18),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 12, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TENANCY DETAILS
  // ==========================================

  Future<void> _showDetails(BookingRequest initialBooking) async {
    final stream = _repository.watchBooking(initialBooking.id);

    await showDialog<void>(
      context: context,

      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.surface,

          insetPadding: const EdgeInsets.all(20),

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),

          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),

            child: StreamBuilder<BookingRequest?>(
              stream: stream,

              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(24),

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        const Text('Unable to load tenancy details.'),

                        TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                          },
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  );
                }

                final booking = snapshot.data ?? initialBooking;

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(24),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,

                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Tenancy details',
                              style: AppTheme.editorial(fontSize: 28),
                            ),
                          ),

                          IconButton(
                            onPressed: () {
                              Navigator.pop(dialogContext);
                            },
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      Text(
                        booking.renterName,
                        style: AppTheme.editorial(fontSize: 30),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        _statusLabel(booking.status),
                        style: TextStyle(color: _statusColor(booking.status)),
                      ),

                      const Divider(height: 36),

                      _detailField('Booking reference', booking.id),

                      _detailField('Property', booking.roomTitle),

                      _detailField('Location', booking.roomLocation),

                      _detailField('Property type', booking.roomType),

                      _detailField(
                        'Monthly rent',
                        _currency.format(booking.monthlyRent),
                      ),

                      _detailField(
                        'Scheduled move-in',
                        _date(booking.moveInDate),
                      ),

                      _detailField(
                        'Estimated move-out',
                        _date(booking.estimatedEndDate),
                      ),

                      _detailField(
                        'Rental duration',
                        '${booking.durationMonths} month(s)',
                      ),

                      _detailField(
                        'Reservation approved',
                        _date(booking.approvedAt),
                      ),

                      if (booking.activatedAt != null)
                        _detailField(
                          'Tenancy activated',
                          _date(booking.activatedAt),
                        ),

                      if (booking.completedAt != null)
                        _detailField(
                          'Tenancy completed',
                          _date(booking.completedAt),
                        ),

                      const Divider(height: 36),

                      const Text(
                        'Estimated total base rent',
                        style: TextStyle(color: AppColors.sage),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        _currency.format(booking.estimatedTotalRent),
                        style: AppTheme.editorial(
                          fontSize: 34,
                          color: AppColors.gold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'Excludes deposits, utilities '
                        'and additional rental fees.',
                        style: TextStyle(color: AppColors.sage, fontSize: 12),
                      ),

                      const SizedBox(height: 24),

                      PremiumButton(
                        label: 'Close',

                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _detailField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const SizedBox(height: 6),

          SelectableText(
            value,
            style: const TextStyle(color: AppColors.ivory, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _emptyState(bool noTenants) {
    return GlassPanel(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),

        child: Column(
          children: [
            const Icon(Icons.groups_outlined, color: AppColors.gold, size: 64),

            const SizedBox(height: 24),

            Text(
              noTenants ? 'No tenants yet.' : 'No matching tenants.',

              textAlign: TextAlign.center,

              style: AppTheme.editorial(fontSize: 28),
            ),

            const SizedBox(height: 12),

            Text(
              noTenants
                  ? 'Approved rental applications '
                        'will appear in this workspace.'
                  : 'Try changing your search '
                        'or tenancy filters.',

              textAlign: TextAlign.center,

              style: const TextStyle(color: AppColors.sage, height: 1.5),
            ),

            const SizedBox(height: 20),

            if (noTenants)
              PremiumButton(
                label: 'Return to applicants',
                outlined: true,

                onPressed: () {
                  Navigator.pop(context);
                },
              )
            else
              TextButton(
                onPressed: () {
                  _searchController.clear();

                  setState(() {
                    _searchQuery = '';
                    _selectedStatus = null;
                  });
                },

                child: const Text('Clear filters'),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // ERROR STATE
  // ==========================================

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.error,
              size: 56,
            ),

            const SizedBox(height: 20),

            Text(
              'Unable to load tenants',
              style: AppTheme.editorial(fontSize: 26),
            ),

            const SizedBox(height: 12),

            const Text(
              'Check your connection and account '
              'permissions, then try again.',

              textAlign: TextAlign.center,

              style: TextStyle(color: AppColors.sage),
            ),

            const SizedBox(height: 24),

            PremiumButton(
              label: 'Try again',
              icon: Icons.refresh,
              onPressed: _refresh,
            ),
          ],
        ),
      ),
    );
  }
}
