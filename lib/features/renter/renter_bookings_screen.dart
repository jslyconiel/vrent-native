import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/booking_request.dart';
import '../../repositories/booking_repository.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_background.dart';

class RenterBookingsScreen extends StatefulWidget {
  final AppUser user;

  const RenterBookingsScreen({super.key, required this.user});

  @override
  State<RenterBookingsScreen> createState() => _RenterBookingsScreenState();
}

class _RenterBookingsScreenState extends State<RenterBookingsScreen> {
  final BookingRepository _repository = BookingRepository();

  final TextEditingController _searchController = TextEditingController();

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 2,
  );

  late Stream<List<BookingRequest>> _bookingStream;

  BookingStatus? _selectedStatus;

  String _searchQuery = '';

  final Set<String> _processing = {};

  @override
  void initState() {
    super.initState();

    _bookingStream = _repository.watchRenterBookings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // STATUS COLORS
  // ==========================================

  Color _statusColor(BookingStatus status) {
    return switch (status) {
      BookingStatus.pending => AppColors.warning,
      BookingStatus.approved => AppColors.gold,
      BookingStatus.rejected => AppColors.error,
      BookingStatus.cancelled => AppColors.sage,
      BookingStatus.active => AppColors.success,
      BookingStatus.completed => AppColors.success,
    };
  }

  IconData _statusIcon(BookingStatus status) {
    return switch (status) {
      BookingStatus.pending => Icons.hourglass_top_rounded,

      BookingStatus.approved => Icons.verified_outlined,

      BookingStatus.rejected => Icons.cancel_outlined,

      BookingStatus.cancelled => Icons.block_outlined,

      BookingStatus.active => Icons.home_outlined,

      BookingStatus.completed => Icons.task_alt,
    };
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Not available';

    return DateFormat('MMM d, yyyy').format(date);
  }

  // ==========================================
  // SEARCH AND FILTER
  // ==========================================

  List<BookingRequest> _filterBookings(List<BookingRequest> bookings) {
    final query = _searchQuery.trim().toLowerCase();

    return bookings.where((booking) {
      final matchesStatus =
          _selectedStatus == null || booking.status == _selectedStatus;

      final searchableText = [
        booking.roomTitle,
        booking.roomLocation,
        booking.roomType,
        booking.ownerName,
        booking.id,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchableText.contains(query);

      return matchesStatus && matchesSearch;
    }).toList();
  }

  // ==========================================
  // CANCEL APPLICATION
  // ==========================================

  Future<void> _cancelBooking(BookingRequest booking) async {
    if (!booking.canCancel || _processing.contains(booking.id)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,

          title: const Text('Cancel application?'),

          content: Text(
            'Are you sure you want to withdraw '
            'your application for '
            '${booking.roomTitle}?\n\n'
            'You may submit a new application '
            'later if the property is available.',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },

              child: const Text('Keep application'),
            ),

            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },

              child: const Text(
                'Cancel application',

                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _processing.add(booking.id);
    });

    try {
      await _repository.cancelBooking(booking.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Application cancelled successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      final message = error is StateError
          ? error.message.toString()
          : 'Unable to cancel the application. '
                'Please refresh and try again.';

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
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
    return PremiumBackground(
      child: SafeArea(
        child: StreamBuilder<List<BookingRequest>>(
          stream: _bookingStream,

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

            final filtered = _filterBookings(bookings);

            return RefreshIndicator(
              color: AppColors.gold,

              onRefresh: () async {
                setState(() {
                  _bookingStream = _repository.watchRenterBookings();
                });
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

                        const SizedBox(height: 28),

                        _statistics(bookings),

                        const SizedBox(height: 28),

                        _searchBar(),

                        const SizedBox(height: 16),

                        _filters(bookings),

                        const SizedBox(height: 24),

                        Text(
                          '${filtered.length} '
                          'application(s)',

                          style: const TextStyle(
                            color: AppColors.sage,
                            fontSize: 13,
                          ),
                        ),

                        const SizedBox(height: 16),

                        if (filtered.isEmpty)
                          _emptyState(bookings.isEmpty)
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 1100
                                  ? 3
                                  : constraints.maxWidth >= 700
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

                                children: filtered
                                    .map(
                                      (booking) => SizedBox(
                                        width: width,

                                        child: _bookingCard(booking),
                                      ),
                                    )
                                    .toList(),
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
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text('YOUR RENTAL JOURNEY', style: AppTheme.eyebrow()),

        const SizedBox(height: 10),

        Text('My bookings', style: AppTheme.editorial(fontSize: 38)),

        const SizedBox(height: 10),

        Text(
          'Welcome, ${widget.user.fullName}. '
          'Track your applications and manage '
          'your rental journey in one place.',

          style: const TextStyle(color: AppColors.sage, height: 1.6),
        ),
      ],
    );
  }

  // ==========================================
  // BOOKING STATISTICS
  // ==========================================

  Widget _statistics(List<BookingRequest> bookings) {
    final pending = bookings.where((booking) => booking.isPending).length;

    final approved = bookings.where((booking) => booking.isApproved).length;

    final active = bookings.where((booking) => booking.isActive).length;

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
                'Total applications',
                bookings.length,
                Icons.assignment_outlined,
                AppColors.gold,
              ),
            ),

            SizedBox(
              width: width,

              child: _statCard(
                'Pending review',
                pending,
                Icons.hourglass_top,
                AppColors.warning,
              ),
            ),

            SizedBox(
              width: width,

              child: _statCard(
                'Approved',
                approved,
                Icons.verified_outlined,
                AppColors.gold,
              ),
            ),

            SizedBox(
              width: width,

              child: _statCard(
                'Active rentals',
                active,
                Icons.home_outlined,
                AppColors.success,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statCard(String title, int count, IconData icon, Color color) {
    return GlassPanel(
      padding: const EdgeInsets.all(18),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            padding: const EdgeInsets.all(10),

            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),

              borderRadius: BorderRadius.circular(12),
            ),

            child: Icon(icon, color: color, size: 22),
          ),

          const SizedBox(height: 18),

          Text(
            count.toString(),

            style: AppTheme.editorial(fontSize: 32, color: color),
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
  // SEARCH BAR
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
        hintText: 'Search your bookings...',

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

  // ==========================================
  // STATUS FILTERS
  // ==========================================

  Widget _filters(List<BookingRequest> bookings) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: Row(
        children: [
          _filterChip(label: 'All', status: null, count: bookings.length),

          for (final status in BookingStatus.values)
            _filterChip(
              label: status.label,
              status: status,

              count: bookings
                  .where((booking) => booking.status == status)
                  .length,
            ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required BookingStatus? status,
    required int count,
  }) {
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

            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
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
  // BOOKING CARD
  // ==========================================

  Widget _bookingCard(BookingRequest booking) {
    return GlassPanel(
      padding: const EdgeInsets.all(14),

      goldBorder: booking.isApproved,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),

                child: SizedBox(
                  height: 180,
                  width: double.infinity,

                  child: booking.roomImageUrl.isEmpty
                      ? _imagePlaceholder()
                      : CachedNetworkImage(
                          imageUrl: booking.roomImageUrl,

                          fit: BoxFit.cover,

                          placeholder: (_, _) => _imagePlaceholder(),

                          errorWidget: (_, _, _) => _imagePlaceholder(),
                        ),
                ),
              ),

              Positioned(
                top: 12,
                left: 12,

                child: _statusBadge(booking.status),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Text(booking.roomType.toUpperCase(), style: AppTheme.eyebrow()),

          const SizedBox(height: 8),

          Text(
            booking.roomTitle,

            maxLines: 2,
            overflow: TextOverflow.ellipsis,

            style: AppTheme.editorial(fontSize: 24),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColors.sage,
                size: 16,
              ),

              const SizedBox(width: 6),

              Expanded(
                child: Text(
                  booking.roomLocation,

                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(color: AppColors.sage, fontSize: 12),
                ),
              ),
            ],
          ),

          const Divider(height: 32, color: AppColors.border),

          _informationRow(
            Icons.payments_outlined,
            'Monthly rent',
            _currency.format(booking.monthlyRent),
          ),

          _informationRow(
            Icons.calendar_today_outlined,
            'Move-in date',
            _formatDate(booking.moveInDate),
          ),

          _informationRow(
            Icons.timelapse_outlined,
            'Rental duration',
            '${booking.durationMonths} month(s)',
          ),

          _informationRow(
            Icons.person_outline,
            'Property owner',
            booking.ownerName,
          ),

          const SizedBox(height: 16),

          _statusNotice(booking),

          const SizedBox(height: 16),

          PremiumButton(
            label: 'View booking details',

            icon: Icons.arrow_forward,

            outlined: true,

            onPressed: () {
              _showBookingDetails(booking);
            },
          ),

          if (booking.canCancel) ...[
            const SizedBox(height: 10),

            TextButton(
              onPressed: _processing.contains(booking.id)
                  ? null
                  : () => _cancelBooking(booking),

              child: Text(
                _processing.contains(booking.id)
                    ? 'Cancelling...'
                    : 'Cancel application',

                style: const TextStyle(color: AppColors.error),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: AppColors.elevated,

      alignment: Alignment.center,

      child: const Icon(Icons.apartment, color: AppColors.gold, size: 52),
    );
  }

  Widget _statusBadge(BookingStatus status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

      decoration: BoxDecoration(
        color: AppColors.background,

        borderRadius: BorderRadius.circular(30),

        border: Border.all(color: color),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(_statusIcon(status), color: color, size: 14),

          const SizedBox(width: 6),

          Text(
            status.label,

            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _informationRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),

      child: Row(
        children: [
          Icon(icon, color: AppColors.sage, size: 17),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              label,

              style: const TextStyle(color: AppColors.sage, fontSize: 12),
            ),
          ),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              value,

              textAlign: TextAlign.end,

              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STATUS NOTICE
  // ==========================================

  Widget _statusNotice(BookingRequest booking) {
    final color = _statusColor(booking.status);

    final message = switch (booking.status) {
      BookingStatus.pending =>
        'Waiting for the property owner '
            'to review your application.',

      BookingStatus.approved =>
        'Your application has been approved. '
            'A slot is reserved for your rental.',

      BookingStatus.rejected =>
        booking.decisionReason.isEmpty
            ? 'Your application was not approved.'
            : 'Reason: ${booking.decisionReason}',

      BookingStatus.cancelled => 'You have withdrawn this application.',

      BookingStatus.active => 'Your tenancy is currently active.',

      BookingStatus.completed =>
        'Your rental period has been marked '
            'as completed.',
    };

    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(_statusIcon(booking.status), color: color, size: 18),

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
  // BOOKING DETAILS DIALOG
  // ==========================================

  Future<void> _showBookingDetails(BookingRequest initialBooking) async {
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
              stream: _repository.watchBooking(initialBooking.id),

              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(24),

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        const Text('Unable to load booking details.'),

                        const SizedBox(height: 16),

                        TextButton(
                          onPressed: () {
                            Navigator.of(dialogContext).pop();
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
                              'Booking details',

                              style: AppTheme.editorial(fontSize: 28),
                            ),
                          ),

                          IconButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                            },

                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      Align(
                        alignment: Alignment.centerLeft,

                        child: _statusBadge(booking.status),
                      ),

                      const SizedBox(height: 18),

                      Text(
                        booking.roomTitle,

                        style: AppTheme.editorial(fontSize: 26),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        booking.roomLocation,

                        style: const TextStyle(color: AppColors.sage),
                      ),

                      const SizedBox(height: 24),

                      _detailField('Booking reference', booking.id),

                      _detailField('Property owner', booking.ownerName),

                      _detailField('Renter', booking.renterName),

                      _detailField(
                        'Monthly rent',
                        _currency.format(booking.monthlyRent),
                      ),

                      _detailField(
                        'Move-in date',
                        _formatDate(booking.moveInDate),
                      ),

                      _detailField(
                        'Rental duration',
                        '${booking.durationMonths} month(s)',
                      ),

                      _detailField(
                        'Estimated end date',
                        _formatDate(booking.estimatedEndDate),
                      ),

                      _detailField(
                        'Application submitted',
                        _formatDate(booking.createdAt),
                      ),

                      if (booking.approvedAt != null)
                        _detailField(
                          'Approved on',
                          _formatDate(booking.approvedAt),
                        ),

                      if (booking.activatedAt != null)
                        _detailField(
                          'Tenancy activated',
                          _formatDate(booking.activatedAt),
                        ),

                      if (booking.completedAt != null)
                        _detailField(
                          'Tenancy completed',
                          _formatDate(booking.completedAt),
                        ),

                      if (booking.message.isNotEmpty)
                        _detailField('Your message', booking.message),

                      if (booking.decisionReason.isNotEmpty)
                        _detailField(
                          'Owner decision reason',
                          booking.decisionReason,
                        ),

                      const Divider(height: 32, color: AppColors.border),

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

                      const SizedBox(height: 8),

                      const Text(
                        'Excludes deposits, utilities '
                        'and additional rental fees.',

                        style: TextStyle(color: AppColors.sage, fontSize: 12),
                      ),

                      const SizedBox(height: 20),

                      _statusNotice(booking),

                      const SizedBox(height: 24),

                      PremiumButton(
                        label: 'Close',

                        onPressed: () {
                          Navigator.of(dialogContext).pop();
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

            style: const TextStyle(
              color: AppColors.ivory,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _emptyState(bool noBookings) {
    return GlassPanel(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 42),

        child: Column(
          children: [
            Container(
              width: 84,
              height: 84,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: AppColors.gold.withValues(alpha: 0.10),
              ),

              child: Icon(
                noBookings ? Icons.calendar_month_outlined : Icons.search_off,

                color: AppColors.gold,
                size: 40,
              ),
            ),

            const SizedBox(height: 24),

            Text(
              noBookings
                  ? 'Your journey starts here'
                  : 'No matching applications',

              textAlign: TextAlign.center,

              style: AppTheme.editorial(fontSize: 26),
            ),

            const SizedBox(height: 12),

            Text(
              noBookings
                  ? 'Explore available properties and '
                        'submit your first rental application.'
                  : 'Try a different search or '
                        'booking status.',

              textAlign: TextAlign.center,

              style: const TextStyle(color: AppColors.sage, height: 1.6),
            ),

            if (!noBookings) ...[
              const SizedBox(height: 20),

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
              'Unable to load bookings',

              textAlign: TextAlign.center,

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

              onPressed: () {
                setState(() {
                  _bookingStream = _repository.watchRenterBookings();
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
