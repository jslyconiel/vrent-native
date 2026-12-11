import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../../core/config/booking_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/booking_request.dart';
import '../../repositories/booking_repository.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_background.dart';

class OwnerApplicantsScreen extends StatefulWidget {
  final AppUser user;

  const OwnerApplicantsScreen({super.key, required this.user});

  @override
  State<OwnerApplicantsScreen> createState() => _OwnerApplicantsScreenState();
}

class _OwnerApplicantsScreenState extends State<OwnerApplicantsScreen> {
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

  String _selectedProperty = '';

  bool _newestFirst = true;

  final Set<String> _processing = {};

  bool get _canApprove =>
      widget.user.role == UserRole.owner &&
      widget.user.isVerified &&
      !widget.user.isSuspended;

  bool get _canReject =>
      widget.user.role == UserRole.owner && !widget.user.isSuspended;

  @override
  void initState() {
    super.initState();

    _bookingStream = _repository.watchOwnerBookings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // STATUS COLORS AND ICONS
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

  String _initials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) return '?';

    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }

    return '${words.first.substring(0, 1)}'
            '${words.last.substring(0, 1)}'
        .toUpperCase();
  }

  // ==========================================
  // SEARCH, FILTER AND SORT
  // ==========================================

  List<BookingRequest> _filterBookings(List<BookingRequest> bookings) {
    final query = _searchQuery.trim().toLowerCase();

    final filtered = bookings.where((booking) {
      final matchesStatus =
          _selectedStatus == null || booking.status == _selectedStatus;

      final matchesProperty =
          _selectedProperty.isEmpty || booking.roomId == _selectedProperty;

      final searchableText = [
        booking.renterName,
        booking.roomTitle,
        booking.roomLocation,
        booking.roomType,
        booking.id,
        booking.message,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchableText.contains(query);

      return matchesStatus && matchesProperty && matchesSearch;
    }).toList();

    final fallback = DateTime.utc(1970);

    filtered.sort((a, b) {
      final first = a.createdAt ?? fallback;
      final second = b.createdAt ?? fallback;

      return _newestFirst ? second.compareTo(first) : first.compareTo(second);
    });

    return filtered;
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  String _errorMessage(Object error) {
    if (error is StateError) {
      return error.message.toString();
    }

    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' =>
          'This action could not be authorized. '
              'Check your account verification and '
              'the current application status.',

        'unavailable' =>
          'Unable to connect to Firebase. '
              'Please try again.',

        'aborted' =>
          'The booking or property was updated '
              'by another transaction. Please try again.',

        'not-found' => 'The booking or property no longer exists.',

        _ => 'Unable to process this application.',
      };
    }

    return 'Something went wrong. Please try again.';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ==========================================
  // APPROVE APPLICATION
  // ==========================================

  Future<void> _approveBooking(BookingRequest booking) async {
    if (!_canApprove ||
        !booking.canApprove ||
        _processing.contains(booking.id)) {
      return;
    }

    if (booking.moveInDate.isBefore(BookingConfig.today)) {
      _showMessage('The requested move-in date has passed.');

      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,

          title: const Text('Approve application?'),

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

                _informationRow(
                  'Monthly rent',
                  _currency.format(booking.monthlyRent),
                ),

                _informationRow(
                  'Move-in date',
                  _formatDate(booking.moveInDate),
                ),

                _informationRow(
                  'Rental duration',
                  '${booking.durationMonths} month(s)',
                ),

                const SizedBox(height: 20),

                _notice(
                  icon: Icons.info_outline,
                  color: AppColors.gold,
                  message:
                      'Approving this application '
                      'will reserve one available '
                      'slot immediately.',
                ),
              ],
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },

              child: const Text('Cancel'),
            ),

            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },

              child: const Text(
                'Confirm approval',

                style: TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    if (_processing.contains(booking.id)) {
      return;
    }

    setState(() {
      _processing.add(booking.id);
    });

    try {
      await _repository.approveBooking(booking.id);

      _showMessage(
        'Application approved. '
        'One rental slot has been reserved.',
      );
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _processing.remove(booking.id);
        });
      }
    }
  }

  // ==========================================
  // REJECT APPLICATION
  // ==========================================

  Future<void> _rejectBooking(BookingRequest booking) async {
    if (!_canReject || !booking.canReject || _processing.contains(booking.id)) {
      return;
    }

    final reason = await showDialog<String>(
      context: context,

      builder: (_) => _RejectionDialog(
        renterName: booking.renterName,
        propertyName: booking.roomTitle,
      ),
    );

    if (reason == null || !mounted) return;

    if (_processing.contains(booking.id)) {
      return;
    }

    setState(() {
      _processing.add(booking.id);
    });

    try {
      await _repository.rejectBooking(bookingId: booking.id, reason: reason);

      _showMessage('Application rejected successfully.');
    } catch (error) {
      _showMessage(_errorMessage(error));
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
                  _bookingStream = _repository.watchOwnerBookings();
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

                        const SizedBox(height: 24),

                        if (!_canApprove) ...[
                          _notice(
                            icon: Icons.shield_outlined,

                            color: AppColors.warning,

                            message:
                                'Owner verification is '
                                'required before you can '
                                'approve rental applications.',
                          ),

                          const SizedBox(height: 20),
                        ],

                        _statistics(bookings),

                        const SizedBox(height: 28),

                        _filterPanel(bookings),

                        const SizedBox(height: 20),

                        _statusFilters(bookings),

                        const SizedBox(height: 24),

                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${filtered.length} '
                                'application(s)',

                                style: const TextStyle(
                                  color: AppColors.sage,
                                  fontSize: 13,
                                ),
                              ),
                            ),

                            IconButton(
                              tooltip: 'Refresh',

                              onPressed: () {
                                setState(() {
                                  _bookingStream = _repository
                                      .watchOwnerBookings();
                                });
                              },

                              icon: const Icon(
                                Icons.refresh,
                                color: AppColors.gold,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        if (filtered.isEmpty)
                          _emptyState(bookings.isEmpty)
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

                                      child: _applicantCard(booking),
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
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text('OWNER MANAGEMENT', style: AppTheme.eyebrow()),

        const SizedBox(height: 10),

        Text('Rental applicants', style: AppTheme.editorial(fontSize: 38)),

        const SizedBox(height: 12),

        const Text(
          'Review rental applications, welcome '
          'new tenants and manage reservations '
          'across your properties.',

          style: TextStyle(color: AppColors.sage, height: 1.6),
        ),
      ],
    );
  }

  // ==========================================
  // STATISTICS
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
                'Total applicants',
                bookings.length,
                Icons.groups_outlined,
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
                'Reserved slots',
                approved,
                Icons.verified_outlined,
                AppColors.gold,
              ),
            ),

            SizedBox(
              width: width,

              child: _statCard(
                'Active tenancies',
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

  Widget _statCard(String title, int value, IconData icon, Color color) {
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

            child: Icon(icon, color: color, size: 24),
          ),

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
  // SEARCH AND PROPERTY FILTER
  // ==========================================

  Widget _filterPanel(List<BookingRequest> bookings) {
    final properties = <String, String>{};

    for (final booking in bookings) {
      properties.putIfAbsent(booking.roomId, () => booking.roomTitle);
    }

    final propertyEntries = properties.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return GlassPanel(
      padding: const EdgeInsets.all(18),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          TextField(
            controller: _searchController,

            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },

            decoration: InputDecoration(
              hintText: 'Search applicants or properties...',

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
          ),

          const SizedBox(height: 16),

          DropdownButtonFormField<String>(
            key: ValueKey(_selectedProperty),

            initialValue: properties.containsKey(_selectedProperty)
                ? _selectedProperty
                : '',

            isExpanded: true,

            decoration: const InputDecoration(
              labelText: 'Filter by property',

              prefixIcon: Icon(Icons.apartment_outlined),
            ),

            items: [
              const DropdownMenuItem(value: '', child: Text('All properties')),

              for (final property in propertyEntries)
                DropdownMenuItem(
                  value: property.key,

                  child: Text(property.value, overflow: TextOverflow.ellipsis),
                ),
            ],

            onChanged: (value) {
              setState(() {
                _selectedProperty = value ?? '';
              });
            },
          ),

          const SizedBox(height: 16),

          DropdownButtonFormField<bool>(
            initialValue: _newestFirst,

            decoration: const InputDecoration(
              labelText: 'Sort applications',

              prefixIcon: Icon(Icons.sort),
            ),

            items: const [
              DropdownMenuItem(value: true, child: Text('Newest first')),

              DropdownMenuItem(value: false, child: Text('Oldest first')),
            ],

            onChanged: (value) {
              setState(() {
                _newestFirst = value ?? true;
              });
            },
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STATUS FILTERS
  // ==========================================

  Widget _statusFilters(List<BookingRequest> bookings) {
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
  // APPLICANT CARD
  // ==========================================

  Widget _applicantCard(BookingRequest booking) {
    final processing = _processing.contains(booking.id);

    final expired = booking.moveInDate.isBefore(BookingConfig.today);

    return GlassPanel(
      goldBorder: booking.isPending,

      padding: const EdgeInsets.all(20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Align(
            alignment: Alignment.centerLeft,

            child: _statusBadge(booking.status),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              _avatar(booking.renterName),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      booking.renterName,

                      maxLines: 2,

                      overflow: TextOverflow.ellipsis,

                      style: AppTheme.editorial(fontSize: 23),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'Rental applicant',

                      style: TextStyle(color: AppColors.sage, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Divider(height: 36, color: AppColors.border),

          Text('APPLIED PROPERTY', style: AppTheme.eyebrow()),

          const SizedBox(height: 10),

          Text(booking.roomTitle, style: AppTheme.editorial(fontSize: 24)),

          const SizedBox(height: 6),

          Text(
            booking.roomLocation,

            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const SizedBox(height: 20),

          _informationRow(
            'Monthly rent',
            _currency.format(booking.monthlyRent),
          ),

          _informationRow('Move-in date', _formatDate(booking.moveInDate)),

          _informationRow(
            'Rental duration',
            '${booking.durationMonths} month(s)',
          ),

          _informationRow('Applied on', _formatDate(booking.createdAt)),

          const Divider(height: 32, color: AppColors.border),

          const Text(
            'Estimated total base rent',

            style: TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const SizedBox(height: 8),

          Text(
            _currency.format(booking.estimatedTotalRent),

            style: AppTheme.editorial(fontSize: 28, color: AppColors.gold),
          ),

          if (booking.message.isNotEmpty) ...[
            const SizedBox(height: 18),

            Container(
              padding: const EdgeInsets.all(14),

              decoration: BoxDecoration(
                color: AppColors.elevated,

                borderRadius: BorderRadius.circular(12),
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  const Text(
                    'Applicant message',

                    style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    booking.message,

                    maxLines: 4,

                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (booking.decisionReason.isNotEmpty) ...[
            const SizedBox(height: 16),

            _notice(
              icon: Icons.info_outline,
              color: AppColors.error,
              message:
                  'Rejection reason: '
                  '${booking.decisionReason}',
            ),
          ],

          if (booking.isPending && expired) ...[
            const SizedBox(height: 16),

            _notice(
              icon: Icons.event_busy,
              color: AppColors.warning,
              message:
                  'The requested move-in date '
                  'has already passed.',
            ),
          ],

          const SizedBox(height: 20),

          PremiumButton(
            label: 'View full application',

            icon: Icons.visibility_outlined,

            outlined: true,

            onPressed: processing ? null : () => _showDetails(booking),
          ),

          if (booking.isPending) ...[
            const SizedBox(height: 12),

            PremiumButton(
              label: 'Approve application',

              icon: Icons.check_circle_outline,

              loading: processing,

              onPressed: processing || !_canApprove || expired
                  ? null
                  : () => _approveBooking(booking),
            ),

            const SizedBox(height: 8),

            TextButton.icon(
              onPressed: processing || !_canReject
                  ? null
                  : () => _rejectBooking(booking),

              icon: const Icon(Icons.close, size: 18),

              label: const Text('Reject application'),

              style: TextButton.styleFrom(foregroundColor: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // APPLICANT AVATAR
  // ==========================================

  Widget _avatar(String name) {
    return Container(
      width: 62,
      height: 62,

      alignment: Alignment.center,

      decoration: BoxDecoration(
        shape: BoxShape.circle,

        color: AppColors.gold.withValues(alpha: 0.12),

        border: Border.all(color: AppColors.gold.withValues(alpha: 0.40)),
      ),

      child: Text(
        _initials(name),

        style: const TextStyle(
          color: AppColors.gold,
          fontSize: 22,
          fontWeight: FontWeight.bold,
        ),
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

        border: Border.all(color: color.withValues(alpha: 0.40)),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(_statusIcon(status), color: color, size: 15),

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

  // ==========================================
  // INFORMATION ROW
  // ==========================================

  Widget _informationRow(String label, String value) {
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
  // NOTICE PANEL
  // ==========================================

  Widget _notice({
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: color, size: 20),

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
  // FULL APPLICATION DETAILS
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
            constraints: const BoxConstraints(maxWidth: 640),

            child: StreamBuilder<BookingRequest?>(
              stream: stream,

              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(24),

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        const Text('Unable to load application.'),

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
                              'Application details',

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

                      const SizedBox(height: 24),

                      Row(
                        children: [
                          _avatar(booking.renterName),

                          const SizedBox(width: 14),

                          Expanded(
                            child: Text(
                              booking.renterName,

                              style: AppTheme.editorial(fontSize: 26),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      _detailField('Booking reference', booking.id),

                      _detailField('Property', booking.roomTitle),

                      _detailField('Property type', booking.roomType),

                      _detailField('Location', booking.roomLocation),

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
                        'Application date',
                        _formatDate(booking.createdAt),
                      ),

                      if (booking.approvedAt != null)
                        _detailField(
                          'Approved on',
                          _formatDate(booking.approvedAt),
                        ),

                      if (booking.activatedAt != null)
                        _detailField(
                          'Activated on',
                          _formatDate(booking.activatedAt),
                        ),

                      if (booking.completedAt != null)
                        _detailField(
                          'Completed on',
                          _formatDate(booking.completedAt),
                        ),

                      _detailField(
                        'Applicant message',
                        booking.message.isEmpty
                            ? 'No message provided.'
                            : booking.message,
                      ),

                      if (booking.decisionReason.isNotEmpty)
                        _detailField(
                          'Rejection reason',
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
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================

  Widget _emptyState(bool noApplications) {
    return GlassPanel(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),

        child: Column(
          children: [
            const Icon(Icons.groups_outlined, color: AppColors.gold, size: 64),

            const SizedBox(height: 24),

            Text(
              noApplications ? 'No applicants yet' : 'No matching applicants',

              textAlign: TextAlign.center,

              style: AppTheme.editorial(fontSize: 28),
            ),

            const SizedBox(height: 12),

            Text(
              noApplications
                  ? 'Rental applications will appear '
                        'here when renters apply for '
                        'your published properties.'
                  : 'Try changing your search '
                        'or application filters.',

              textAlign: TextAlign.center,

              style: const TextStyle(color: AppColors.sage, height: 1.6),
            ),

            if (!noApplications) ...[
              const SizedBox(height: 20),

              TextButton(
                onPressed: () {
                  _searchController.clear();

                  setState(() {
                    _searchQuery = '';
                    _selectedStatus = null;
                    _selectedProperty = '';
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
              'Unable to load applicants',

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
                  _bookingStream = _repository.watchOwnerBookings();
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// REJECTION REASON DIALOG
// ==========================================

class _RejectionDialog extends StatefulWidget {
  final String renterName;
  final String propertyName;

  const _RejectionDialog({
    required this.renterName,
    required this.propertyName,
  });

  @override
  State<_RejectionDialog> createState() => _RejectionDialogState();
}

class _RejectionDialogState extends State<_RejectionDialog> {
  final _formKey = GlobalKey<FormState>();

  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    Navigator.of(context).pop(_reasonController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,

      title: const Text('Reject application'),

      content: SizedBox(
        width: 440,

        child: SingleChildScrollView(
          child: Form(
            key: _formKey,

            child: Column(
              mainAxisSize: MainAxisSize.min,

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  widget.renterName,

                  style: AppTheme.editorial(fontSize: 24),
                ),

                const SizedBox(height: 6),

                Text(
                  widget.propertyName,

                  style: const TextStyle(color: AppColors.sage),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Please provide a clear and '
                  'respectful reason for rejecting '
                  'this rental application.',

                  style: TextStyle(color: AppColors.sage, height: 1.5),
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _reasonController,

                  maxLines: 5,

                  maxLength: BookingConfig.maximumReasonLength,

                  decoration: const InputDecoration(
                    labelText: 'Rejection reason',

                    hintText: 'Enter the reason here...',
                  ),

                  validator: (value) {
                    if (!BookingConfig.isValidDecisionReason(value ?? '')) {
                      return 'Enter 5–500 characters.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                const Text(
                  'This reason will be visible '
                  'to the renter.',

                  style: TextStyle(color: AppColors.warning, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),

      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },

          child: const Text('Cancel'),
        ),

        TextButton(
          onPressed: _confirm,

          child: const Text(
            'Confirm rejection',

            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
