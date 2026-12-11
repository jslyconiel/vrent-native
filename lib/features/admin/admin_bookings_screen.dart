import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/booking_request.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_empty_state.dart';

class AdminBookingsScreen extends StatefulWidget {
  final AppUser user;

  const AdminBookingsScreen({super.key, required this.user});

  @override
  State<AdminBookingsScreen> createState() => _AdminBookingsScreenState();
}

class _AdminBookingsScreenState extends State<AdminBookingsScreen> {
  final TextEditingController _searchController = TextEditingController();

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 2,
  );

  Stream<List<BookingRequest>>? _stream;

  BookingStatus? _selectedStatus;

  String _searchQuery = '';

  bool _newestFirst = true;

  // ==========================================
  // ACCESS CONTROL
  // ==========================================

  bool get _canAccess =>
      !widget.user.isSuspended &&
      (widget.user.role == UserRole.admin ||
          widget.user.role == UserRole.superAdmin);

  @override
  void initState() {
    super.initState();

    if (_canAccess) {
      _stream = _watchBookings();
    }
  }

  @override
  void didUpdateWidget(covariant AdminBookingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!_canAccess) {
      _stream = null;
    } else if (_stream == null || oldWidget.user.uid != widget.user.uid) {
      _stream = _watchBookings();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // FIRESTORE STREAM
  // ==========================================

  Stream<List<BookingRequest>> _watchBookings() {
    return FirebaseFirestore.instance
        .collection('booking_requests')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    BookingRequest.fromMap(document.id, document.data()),
              )
              .toList(),
        );
  }

  void _refresh() {
    if (!_canAccess) return;

    setState(() {
      _stream = _watchBookings();
    });
  }

  // ==========================================
  // FORMATTERS
  // ==========================================

  String _date(DateTime? value) {
    if (value == null) return 'Not available';

    return DateFormat('MMM d, yyyy').format(value);
  }

  String _timestamp(DateTime? value) {
    if (value == null) return 'Not available';

    final philippinesTime = value.toUtc().add(const Duration(hours: 8));

    return '${DateFormat('MMM d, yyyy • h:mm a').format(philippinesTime)} PHT';
  }

  Color _statusColor(BookingStatus status) {
    return switch (status) {
      BookingStatus.pending => AppColors.warning,
      BookingStatus.approved => AppColors.gold,
      BookingStatus.active => AppColors.success,
      BookingStatus.completed => AppColors.sage,
      BookingStatus.rejected => AppColors.error,
      BookingStatus.cancelled => AppColors.muted,
    };
  }

  IconData _statusIcon(BookingStatus status) {
    return switch (status) {
      BookingStatus.pending => Icons.schedule,
      BookingStatus.approved => Icons.event_available,
      BookingStatus.active => Icons.home_outlined,
      BookingStatus.completed => Icons.task_alt,
      BookingStatus.rejected => Icons.cancel_outlined,
      BookingStatus.cancelled => Icons.block,
    };
  }

  // ==========================================
  // SEARCH AND SORT
  // ==========================================

  List<BookingRequest> _filter(List<BookingRequest> bookings) {
    final query = _searchQuery.trim().toLowerCase();

    final result = bookings.where((booking) {
      final matchesStatus =
          _selectedStatus == null || booking.status == _selectedStatus;

      final searchable = [
        booking.id,
        booking.roomId,
        booking.roomTitle,
        booking.roomType,
        booking.roomLocation,
        booking.ownerId,
        booking.ownerName,
        booking.renterId,
        booking.renterName,
      ].join(' ').toLowerCase();

      return matchesStatus && (query.isEmpty || searchable.contains(query));
    }).toList();

    result.sort((a, b) {
      final first = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      final second = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      return _newestFirst ? second.compareTo(first) : first.compareTo(second);
    });

    return result;
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _searchQuery = '';
      _selectedStatus = null;
      _newestFirst = true;
    });
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    if (!_canAccess) {
      return const PremiumEmptyState(
        icon: Icons.lock_outline,
        title: 'Access restricted',
        description:
            'Only authorized administrators can '
            'access platform booking records.',
      );
    }

    return StreamBuilder<List<BookingRequest>>(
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

        final bookings = snapshot.data!;
        final filtered = _filter(bookings);

        return RefreshIndicator(
          color: AppColors.gold,
          onRefresh: () async {
            _refresh();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1500),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),

                    const SizedBox(height: 24),

                    _securityNotice(),

                    const SizedBox(height: 24),

                    _statistics(bookings),

                    const SizedBox(height: 24),

                    _rentalSummary(bookings),

                    const SizedBox(height: 24),

                    _searchBar(),

                    const SizedBox(height: 16),

                    _filters(bookings),

                    const SizedBox(height: 16),

                    _resultsHeader(filtered.length),

                    const SizedBox(height: 20),

                    if (filtered.isEmpty)
                      PremiumEmptyState(
                        icon: Icons.assignment_outlined,
                        title: bookings.isEmpty
                            ? 'No booking records yet.'
                            : 'No matching bookings.',
                        description: bookings.isEmpty
                            ? 'Rental applications will '
                                  'appear here once submitted.'
                            : 'Try adjusting your search '
                                  'or booking status filters.',
                        actionLabel: 'Clear filters',
                        onAction: _clearFilters,
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 1150
                              ? 3
                              : constraints.maxWidth >= 720
                              ? 2
                              : 1;

                          const spacing = 18.0;

                          final width =
                              (constraints.maxWidth - spacing * (columns - 1)) /
                              columns;

                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: [
                              for (final booking in filtered)
                                SizedBox(
                                  width: width,
                                  child: _bookingCard(booking),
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
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PLATFORM OPERATIONS', style: AppTheme.eyebrow()),

              const SizedBox(height: 10),

              Text(
                'Booking oversight.',
                style: AppTheme.editorial(fontSize: 38),
              ),

              const SizedBox(height: 12),

              const Text(
                'Monitor rental applications, '
                'reservations and tenancy records '
                'across the VRent platform.',
                style: TextStyle(color: AppColors.sage, height: 1.6),
              ),
            ],
          ),
        ),

        IconButton(
          tooltip: 'Refresh bookings',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh, color: AppColors.gold),
        ),
      ],
    );
  }

  // ==========================================
  // SECURITY NOTICE
  // ==========================================

  Widget _securityNotice() {
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          const Icon(
            Icons.admin_panel_settings_outlined,
            color: AppColors.gold,
            size: 32,
          ),

          const SizedBox(width: 16),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.user.role == UserRole.superAdmin
                      ? 'Super Administrator'
                      : 'Administrator',
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Read-only oversight. Booking decisions '
                  'and tenancy changes remain under '
                  'authorized owner and renter control.',
                  style: TextStyle(
                    color: AppColors.sage,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PLATFORM STATISTICS
  // ==========================================

  Widget _statistics(List<BookingRequest> bookings) {
    int count(BookingStatus status) {
      return bookings.where((booking) => booking.status == status).length;
    }

    final cards = [
      _statCard(
        'Total bookings',
        bookings.length,
        Icons.assignment_outlined,
        AppColors.gold,
      ),

      _statCard(
        'Pending',
        count(BookingStatus.pending),
        Icons.schedule,
        AppColors.warning,
      ),

      _statCard(
        'Approved',
        count(BookingStatus.approved),
        Icons.event_available,
        AppColors.gold,
      ),

      _statCard(
        'Active tenants',
        count(BookingStatus.active),
        Icons.groups_outlined,
        AppColors.success,
      ),

      _statCard(
        'Completed',
        count(BookingStatus.completed),
        Icons.task_alt,
        AppColors.sage,
      ),

      _statCard(
        'Rejected',
        count(BookingStatus.rejected),
        Icons.cancel_outlined,
        AppColors.error,
      ),

      _statCard(
        'Cancelled',
        count(BookingStatus.cancelled),
        Icons.block,
        AppColors.muted,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 4
            : constraints.maxWidth >= 600
            ? 3
            : 2;

        const spacing = 12.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  Widget _statCard(String title, int value, IconData icon, Color color) {
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),

          const SizedBox(height: 16),

          Text(
            value.toString(),
            style: AppTheme.editorial(fontSize: 34, color: color),
          ),

          const SizedBox(height: 6),

          Text(
            title,
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RENTAL VALUE SUMMARY
  // ==========================================

  Widget _rentalSummary(List<BookingRequest> bookings) {
    final activeRent = bookings
        .where((booking) => booking.status == BookingStatus.active)
        .fold<double>(0, (total, booking) => total + booking.monthlyRent);

    final reservedRent = bookings
        .where((booking) => booking.status == BookingStatus.approved)
        .fold<double>(0, (total, booking) => total + booking.monthlyRent);

    final completedValue = bookings
        .where((booking) => booking.status == BookingStatus.completed)
        .fold<double>(
          0,
          (total, booking) => total + booking.estimatedTotalRent,
        );

    return GlassPanel(
      goldBorder: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PLATFORM RENTAL ACTIVITY', style: AppTheme.eyebrow()),

          const SizedBox(height: 18),

          const Text(
            'Estimated monthly active rent',
            style: TextStyle(color: AppColors.sage),
          ),

          const SizedBox(height: 10),

          Text(
            _currency.format(activeRent),
            style: AppTheme.editorial(fontSize: 36, color: AppColors.gold),
          ),

          const Divider(height: 36),

          _info('Reserved monthly rent', _currency.format(reservedRent)),

          _info(
            'Potential combined monthly rent',
            _currency.format(activeRent + reservedRent),
          ),

          _info(
            'Completed scheduled contract value',
            _currency.format(completedValue),
          ),

          const SizedBox(height: 14),

          const Text(
            'These figures are estimated rental values, '
            'not verified payments, collected revenue '
            'or VRent platform earnings.',
            style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SEARCH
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
        hintText: 'Search renter, owner, property or reference...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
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

  // ==========================================
  // FILTERS
  // ==========================================

  Widget _filters(List<BookingRequest> bookings) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _filterChip('All', null, bookings.length),

          for (final status in BookingStatus.values)
            _filterChip(
              status.label,
              status,
              bookings.where((booking) => booking.status == status).length,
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

  Widget _resultsHeader(int count) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$count booking record(s)',
            style: const TextStyle(color: AppColors.sage),
          ),
        ),

        TextButton.icon(
          onPressed: () {
            setState(() {
              _newestFirst = !_newestFirst;
            });
          },
          icon: const Icon(Icons.sort),
          label: Text(_newestFirst ? 'Newest first' : 'Oldest first'),
        ),
      ],
    );
  }

  // ==========================================
  // BOOKING CARD
  // ==========================================

  Widget _bookingCard(BookingRequest booking) {
    final color = _statusColor(booking.status);

    return GlassPanel(
      padding: const EdgeInsets.all(20),
      goldBorder: booking.status == BookingStatus.active,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: _statusBadge(booking.status),
          ),

          const SizedBox(height: 20),

          Text(booking.roomTitle, style: AppTheme.editorial(fontSize: 25)),

          const SizedBox(height: 8),

          Text(
            booking.roomLocation,
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const Divider(height: 32),

          _person(Icons.person_outline, 'Renter', booking.renterName),

          const SizedBox(height: 16),

          _person(Icons.business_outlined, 'Property owner', booking.ownerName),

          const Divider(height: 32),

          _info('Monthly rent', _currency.format(booking.monthlyRent)),

          _info('Move-in date', _date(booking.moveInDate)),

          _info('Duration', '${booking.durationMonths} month(s)'),

          _info('Estimated move-out', _date(booking.estimatedEndDate)),

          _info('Application date', _date(booking.createdAt)),

          if (booking.decisionReason.isNotEmpty) ...[
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Decision reason: '
                '${booking.decisionReason}',
                style: TextStyle(color: color, fontSize: 12, height: 1.5),
              ),
            ),
          ],

          const SizedBox(height: 20),

          PremiumButton(
            label: 'View booking details',
            icon: Icons.visibility_outlined,
            outlined: true,
            onPressed: () => _showDetails(booking),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STATUS BADGE
  // ==========================================

  Widget _statusBadge(BookingStatus status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(status), color: color, size: 15),

          const SizedBox(width: 7),

          Text(
            status.label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _person(IconData icon, String label, String name) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: AppColors.elevated,
          child: Icon(icon, color: AppColors.gold, size: 20),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppColors.sage, fontSize: 11),
              ),

              const SizedBox(height: 5),

              Text(
                name,
                style: const TextStyle(
                  color: AppColors.ivory,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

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

  // ==========================================
  // BOOKING DETAILS
  // ==========================================

  Future<void> _showDetails(BookingRequest booking) async {
    if (!_canAccess) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.surface,
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('booking_requests')
                  .doc(booking.id)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError ||
                    (snapshot.hasData && !snapshot.data!.exists)) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Booking details are unavailable.'),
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

                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.gold),
                    ),
                  );
                }

                final record = BookingRequest.fromMap(
                  snapshot.data!.id,
                  snapshot.data!.data()!,
                );

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Booking details',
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

                      const SizedBox(height: 16),

                      Align(
                        alignment: Alignment.centerLeft,
                        child: _statusBadge(record.status),
                      ),

                      const SizedBox(height: 20),

                      _sectionTitle('Booking reference'),

                      _detailField('Booking ID', record.id),

                      _detailField('Property ID', record.roomId),

                      _sectionTitle('Property information'),

                      _detailField('Property name', record.roomTitle),

                      _detailField('Property type', record.roomType),

                      _detailField('Location', record.roomLocation),

                      _sectionTitle('Participants'),

                      _detailField('Renter name', record.renterName),

                      _detailField('Renter ID', record.renterId),

                      _detailField('Owner name', record.ownerName),

                      _detailField('Owner ID', record.ownerId),

                      _sectionTitle('Rental agreement'),

                      _detailField(
                        'Monthly rent',
                        _currency.format(record.monthlyRent),
                      ),

                      _detailField(
                        'Scheduled move-in',
                        _date(record.moveInDate),
                      ),

                      _detailField(
                        'Estimated move-out',
                        _date(record.estimatedEndDate),
                      ),

                      _detailField(
                        'Rental duration',
                        '${record.durationMonths} month(s)',
                      ),

                      _detailField(
                        'Estimated total rent',
                        _currency.format(record.estimatedTotalRent),
                      ),

                      if (record.message.isNotEmpty)
                        _detailField('Application message', record.message),

                      if (record.decisionReason.isNotEmpty)
                        _detailField('Decision reason', record.decisionReason),

                      _sectionTitle('Booking timeline'),

                      _timelineItem(
                        'Application submitted',
                        record.createdAt,
                        Icons.assignment_outlined,
                      ),

                      if (record.approvedAt != null)
                        _timelineItem(
                          'Application approved',
                          record.approvedAt,
                          Icons.event_available,
                        ),

                      if (record.activatedAt != null)
                        _timelineItem(
                          'Tenancy activated',
                          record.activatedAt,
                          Icons.home_outlined,
                        ),

                      if (record.completedAt != null)
                        _timelineItem(
                          'Tenancy completed',
                          record.completedAt,
                          Icons.task_alt,
                        ),

                      if (record.status == BookingStatus.rejected)
                        _timelineItem(
                          'Application rejected',
                          record.updatedAt,
                          Icons.cancel_outlined,
                        ),

                      if (record.status == BookingStatus.cancelled)
                        _timelineItem(
                          'Application cancelled',
                          record.updatedAt,
                          Icons.block,
                        ),

                      _timelineItem(
                        'Last updated',
                        record.updatedAt,
                        Icons.update,
                      ),

                      const SizedBox(height: 20),

                      PremiumButton(
                        label: 'Close booking record',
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

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),

          const SizedBox(height: 14),

          Text(
            title,
            style: AppTheme.editorial(fontSize: 23, color: AppColors.gold),
          ),
        ],
      ),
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

  Widget _timelineItem(String title, DateTime? timestamp, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.elevated,
            child: Icon(icon, color: AppColors.gold, size: 20),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  _timestamp(timestamp),
                  style: const TextStyle(color: AppColors.sage, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ERROR STATE
  // ==========================================

  Widget _errorState() {
    return PremiumEmptyState(
      icon: Icons.cloud_off_outlined,
      title: 'Unable to load booking records.',
      description:
          'Check your administrator permissions '
          'and Firebase connection.',
      actionLabel: 'Try again',
      onAction: _refresh,
    );
  }
}
