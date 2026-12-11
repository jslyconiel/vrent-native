import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../core/config/booking_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/room.dart';
import '../../repositories/booking_repository.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_background.dart';

class BookingApplicationScreen extends StatefulWidget {
  final Room room;

  const BookingApplicationScreen({super.key, required this.room});

  @override
  State<BookingApplicationScreen> createState() =>
      _BookingApplicationScreenState();
}

class _BookingApplicationScreenState extends State<BookingApplicationScreen> {
  final BookingRepository _repository = BookingRepository();

  final _formKey = GlobalKey<FormState>();

  final _messageController = TextEditingController();

  final _durationController = TextEditingController();

  final _currency = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 2,
  );

  DateTime _moveInDate = BookingConfig.today;

  bool _agreed = false;
  bool _submitting = false;
  bool _checking = true;
  bool _hasOpenBooking = false;

  String? _error;

  Room get room => widget.room;

  int get _duration => int.tryParse(_durationController.text) ?? 0;

  double get _estimatedTotal => room.price * _duration;

  bool get _available =>
      room.isPublished && !room.isRestricted && room.slotsAvailable > 0;

  @override
  void initState() {
    super.initState();

    _durationController.text = room.minimumStayMonths.toString();

    final availableFrom = DateTime.tryParse(room.availableFrom);

    if (availableFrom != null) {
      final normalized = BookingConfig.normalizeDate(availableFrom);

      if (normalized.isAfter(_moveInDate)) {
        _moveInDate = normalized;
      }
    }

    _checkExistingBooking();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  // ==========================================
  // CHECK EXISTING APPLICATION
  // ==========================================

  Future<void> _checkExistingBooking() async {
    setState(() {
      _checking = true;
      _error = null;
    });

    try {
      final exists = await _repository.hasOpenBooking(room.id);

      if (!mounted) return;

      setState(() {
        _hasOpenBooking = exists;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = _errorMessage(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
        });
      }
    }
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  String _errorMessage(Object error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' =>
          'This application could not be authorized. '
              'Check your account and property availability.',

        'unavailable' =>
          'Unable to connect to the server. '
              'Please try again.',

        'aborted' =>
          'The property information changed. '
              'Please try again.',

        _ => error.message ?? 'Unable to process your application.',
      };
    }

    if (error is StateError) {
      return error.message.toString();
    }

    return 'Something went wrong. Please try again.';
  }

  // ==========================================
  // DATE PICKER
  // ==========================================

  Future<void> _selectMoveInDate() async {
    var firstDate = BookingConfig.today;

    final availableFrom = DateTime.tryParse(room.availableFrom);

    if (availableFrom != null) {
      final normalized = BookingConfig.normalizeDate(availableFrom);

      if (normalized.isAfter(firstDate)) {
        firstDate = normalized;
      }
    }

    final lastDate = BookingConfig.latestMoveInDate;

    if (firstDate.isAfter(lastDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This property is not available within '
            'the current booking period.',
          ),
        ),
      );

      return;
    }

    var initialDate = _moveInDate;

    if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    }

    if (initialDate.isAfter(lastDate)) {
      initialDate = lastDate;
    }

    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'SELECT MOVE-IN DATE',
    );

    if (selected == null || !mounted) return;

    setState(() {
      _moveInDate = BookingConfig.normalizeDate(selected);
    });
  }

  // ==========================================
  // SUBMIT APPLICATION
  // ==========================================

  Future<void> _submit() async {
    if (_submitting ||
        _checking ||
        _hasOpenBooking ||
        !_available ||
        !_agreed) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (!BookingConfig.isValidMoveInDate(_moveInDate)) {
      setState(() {
        _error = 'Please select a valid move-in date.';
      });

      return;
    }

    final availableFrom = DateTime.tryParse(room.availableFrom);

    if (availableFrom != null &&
        _moveInDate.isBefore(BookingConfig.normalizeDate(availableFrom))) {
      setState(() {
        _error = 'Select a date when the property is available.';
      });

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final bookingId = await _repository.submitBooking(
        roomId: room.id,
        moveInDate: _moveInDate,
        durationMonths: _duration,
        message: _messageController.text,
      );

      if (!mounted) return;

      setState(() {
        _hasOpenBooking = true;
        _submitting = false;
      });

      await _showSuccess(bookingId);

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = _errorMessage(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  // ==========================================
  // SUCCESS DIALOG
  // ==========================================

  Future<void> _showSuccess(String bookingId) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),

          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_outline,
                  color: AppColors.success,
                  size: 42,
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Application submitted',
                textAlign: TextAlign.center,
                style: AppTheme.editorial(fontSize: 28),
              ),

              const SizedBox(height: 12),

              const Text(
                'Your rental application has been '
                'sent to the property owner for review.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.sage, height: 1.5),
              ),

              const SizedBox(height: 20),

              const Text(
                'BOOKING REFERENCE',
                style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 11,
                  letterSpacing: 2,
                ),
              ),

              const SizedBox(height: 8),

              SelectableText(
                bookingId,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.ivory,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 24),

              PremiumButton(
                label: 'Done',
                icon: Icons.check,
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          backgroundColor: AppColors.background,

          title: const Text('Rental application'),

          centerTitle: true,
        ),

        body: PremiumBackground(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),

              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),

                  child: Form(
                    key: _formKey,

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,

                      children: [
                        _header(),

                        const SizedBox(height: 28),

                        _propertyCard(),

                        const SizedBox(height: 24),

                        if (_checking)
                          const LinearProgressIndicator(color: AppColors.gold),

                        if (_hasOpenBooking)
                          _notice(
                            icon: Icons.info_outline,
                            title: 'Application already exists',
                            message:
                                'You already have an open '
                                'application for this property.',
                            color: AppColors.gold,
                          ),

                        if (!_available)
                          _notice(
                            icon: Icons.block,
                            title: 'Property unavailable',
                            message:
                                'This property is not currently '
                                'accepting applications.',
                            color: AppColors.error,
                          ),

                        const SizedBox(height: 20),

                        _applicationForm(),

                        const SizedBox(height: 24),

                        _rentalSummary(),

                        const SizedBox(height: 24),

                        _agreement(),

                        if (_error != null) ...[
                          const SizedBox(height: 16),

                          _notice(
                            icon: Icons.error_outline,
                            title: 'Unable to continue',
                            message: _error!,
                            color: AppColors.error,
                          ),

                          TextButton(
                            onPressed: _submitting
                                ? null
                                : _checkExistingBooking,
                            child: const Text('Refresh application status'),
                          ),
                        ],

                        const SizedBox(height: 24),

                        PremiumButton(
                          label: _hasOpenBooking
                              ? 'Application already submitted'
                              : 'Submit rental application',

                          icon: Icons.arrow_forward,

                          loading: _submitting,

                          onPressed:
                              _submitting ||
                                  _checking ||
                                  _hasOpenBooking ||
                                  !_available ||
                                  !_agreed
                              ? null
                              : _submit,
                        ),

                        const SizedBox(height: 16),

                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,

                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 14,
                              color: AppColors.sage,
                            ),

                            SizedBox(width: 8),

                            Flexible(
                              child: Text(
                                'No payment required to apply',
                                style: TextStyle(
                                  color: AppColors.sage,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ),
            ),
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
        Text('YOUR NEXT HOME AWAITS', style: AppTheme.eyebrow()),

        const SizedBox(height: 12),

        Text(
          'Begin your next chapter.',
          style: AppTheme.editorial(fontSize: 38),
        ),

        const SizedBox(height: 12),

        const Text(
          'Complete your rental application below. '
          'The property owner will review your request.',
          style: TextStyle(color: AppColors.sage, fontSize: 14, height: 1.6),
        ),
      ],
    );
  }

  // ==========================================
  // PROPERTY CARD
  // ==========================================

  Widget _propertyCard() {
    return GlassPanel(
      goldBorder: true,

      padding: const EdgeInsets.all(18),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),

            child: SizedBox(
              height: 200,
              width: double.infinity,

              child: room.imageUrl.isEmpty
                  ? _imagePlaceholder()
                  : CachedNetworkImage(
                      imageUrl: room.imageUrl,
                      fit: BoxFit.cover,

                      placeholder: (_, _) => _imagePlaceholder(),

                      errorWidget: (_, _, _) => _imagePlaceholder(),
                    ),
            ),
          ),

          const SizedBox(height: 20),

          Text(room.type.toUpperCase(), style: AppTheme.eyebrow()),

          const SizedBox(height: 8),

          Text(room.title, style: AppTheme.editorial(fontSize: 28)),

          const SizedBox(height: 10),

          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColors.sage,
                size: 18,
              ),

              const SizedBox(width: 6),

              Expanded(
                child: Text(
                  room.location,
                  style: const TextStyle(color: AppColors.sage),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Text(
            '${_currency.format(room.price)} / month',
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 10,
            runSpacing: 10,

            children: [
              _chip(
                Icons.bed_outlined,
                '${room.slotsAvailable} slots available',
                _available ? AppColors.success : AppColors.error,
              ),

              _chip(
                Icons.calendar_month_outlined,
                'Minimum ${room.minimumStayMonths} month(s)',
                AppColors.gold,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: AppColors.elevated,

      alignment: Alignment.center,

      child: const Icon(Icons.apartment, color: AppColors.gold, size: 56),
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),

        borderRadius: BorderRadius.circular(30),

        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(icon, color: color, size: 15),

          const SizedBox(width: 6),

          Text(label, style: TextStyle(color: color, fontSize: 11)),
        ],
      ),
    );
  }

  // ==========================================
  // APPLICATION FORM
  // ==========================================

  Widget _applicationForm() {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text('Rental preferences', style: AppTheme.editorial(fontSize: 26)),

          const SizedBox(height: 24),

          _fieldLabel('Preferred move-in date'),

          const SizedBox(height: 10),

          InkWell(
            onTap: _submitting ? null : _selectMoveInDate,

            borderRadius: BorderRadius.circular(14),

            child: InputDecorator(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.calendar_today_outlined),

                suffixIcon: Icon(Icons.keyboard_arrow_down),
              ),

              child: Text(DateFormat('MMMM d, yyyy').format(_moveInDate)),
            ),
          ),

          const SizedBox(height: 24),

          _fieldLabel('Rental duration'),

          const SizedBox(height: 10),

          TextFormField(
            controller: _durationController,

            enabled: !_submitting,

            keyboardType: TextInputType.number,

            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.timelapse_outlined),

              suffixText: 'months',
            ),

            onChanged: (_) => setState(() {}),

            validator: (value) {
              final duration = int.tryParse(value ?? '');

              if (duration == null ||
                  !BookingConfig.isValidDuration(
                    duration: duration,
                    propertyMinimumStay: room.minimumStayMonths,
                  )) {
                return 'Enter ${room.minimumStayMonths}'
                    '–120 months.';
              }

              return null;
            },
          ),

          const SizedBox(height: 8),

          Text(
            'Minimum stay: '
            '${room.minimumStayMonths} month(s)',
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const SizedBox(height: 24),

          _fieldLabel('Message to property owner'),

          const SizedBox(height: 10),

          TextFormField(
            controller: _messageController,

            enabled: !_submitting,

            maxLines: 5,

            maxLength: BookingConfig.maximumMessageLength,

            decoration: const InputDecoration(
              hintText:
                  'Introduce yourself and describe '
                  'your rental requirements...',
              alignLabelWithHint: true,
            ),

            validator: (value) {
              if (!BookingConfig.isValidMessage(value ?? '')) {
                return 'Your message is too long.';
              }

              return null;
            },
          ),

          const Text(
            'Optional. Avoid including passwords, '
            'financial information or sensitive documents.',
            style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.ivory,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // ==========================================
  // RENTAL SUMMARY
  // ==========================================

  Widget _rentalSummary() {
    return GlassPanel(
      goldBorder: true,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text('RENTAL SUMMARY', style: AppTheme.eyebrow()),

          const SizedBox(height: 20),

          _summaryRow('Monthly rent', _currency.format(room.price)),

          _summaryRow('Rental duration', '$_duration month(s)'),

          _summaryRow(
            'Move-in date',
            DateFormat('MMM d, yyyy').format(_moveInDate),
          ),

          _summaryRow('Property owner', room.ownerName),

          const Divider(height: 32, color: AppColors.border),

          const Text(
            'Estimated total base rent',
            style: TextStyle(color: AppColors.sage, fontSize: 13),
          ),

          const SizedBox(height: 10),

          Text(
            _currency.format(_duration > 0 ? _estimatedTotal : 0),
            style: AppTheme.editorial(fontSize: 36, color: AppColors.gold),
          ),

          const SizedBox(height: 12),

          const Text(
            'Excludes security deposits, utility '
            'charges and other agreed rental fees. '
            'The final application uses the current '
            'property price stored in Firebase.',
            style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),

      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: AppColors.sage)),
          ),

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,

              style: const TextStyle(
                color: AppColors.ivory,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // APPLICATION AGREEMENT
  // ==========================================

  Widget _agreement() {
    return GlassPanel(
      padding: const EdgeInsets.all(12),

      child: CheckboxListTile(
        value: _agreed,

        onChanged: _submitting
            ? null
            : (value) {
                setState(() {
                  _agreed = value ?? false;
                });
              },

        activeColor: AppColors.gold,

        checkColor: AppColors.background,

        controlAffinity: ListTileControlAffinity.leading,

        title: const Text(
          'Application acknowledgment',
          style: TextStyle(color: AppColors.ivory, fontWeight: FontWeight.w600),
        ),

        subtitle: const Padding(
          padding: EdgeInsets.only(top: 8),

          child: Text(
            'I understand that submitting this '
            'application does not guarantee a reservation. '
            'My application is subject to owner approval.',
            style: TextStyle(color: AppColors.sage, height: 1.5, fontSize: 12),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // NOTICE PANEL
  // ==========================================

  Widget _notice({
    required IconData icon,
    required String title,
    required String message,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),

      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: color),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  title,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 8),

                Text(
                  message,
                  style: const TextStyle(color: AppColors.sage, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
