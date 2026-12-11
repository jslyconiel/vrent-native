import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../models/app_payment.dart';
import '../models/payment_types.dart';
import '../repositories/payment_repository.dart';
import '../services/payment_api.dart';
import 'payment_submission_screen.dart';

class PaymentDetailsScreen extends StatefulWidget {
  final String paymentId;
  final String currentUserId;
  final bool isSuspended;

  final Future<void> Function(String receiptId)? onOpenReceipt;

  const PaymentDetailsScreen({
    super.key,
    required this.paymentId,
    required this.currentUserId,
    this.isSuspended = false,
    this.onOpenReceipt,
  });

  @override
  State<PaymentDetailsScreen> createState() => _PaymentDetailsScreenState();
}

class _PaymentDetailsScreenState extends State<PaymentDetailsScreen> {
  static const _background = Color(0xFF081F19);
  static const _surface = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _border = Color(0xFF29483C);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _success = Color(0xFF55C995);
  static const _warning = Color(0xFFE6B85C);
  static const _danger = Color(0xFFE57373);

  final _repository = PaymentRepository();
  final _api = PaymentApi();

  StreamSubscription<User?>? _authSubscription;

  AppPayment? _payment;

  bool _loading = true;
  bool _opening = false;

  String? _error;

  int _loadVersion = 0;

  bool get _validSession =>
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  @override
  void initState() {
    super.initState();

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      if (user?.uid != widget.currentUserId) {
        _loadVersion++;

        setState(() {
          _payment = null;
          _loading = false;
          _error = 'Your session has changed.';
        });
      }
    });

    _loadPayment();
  }

  @override
  void didUpdateWidget(covariant PaymentDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.paymentId != widget.paymentId ||
        oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isSuspended != widget.isSuspended) {
      _loadPayment();
    }
  }

  @override
  void dispose() {
    _loadVersion++;
    _authSubscription?.cancel();
    _api.dispose();

    super.dispose();
  }

  Future<void> _loadPayment() async {
    final version = ++_loadVersion;

    setState(() {
      _loading = true;
      _payment = null;
      _error = null;
    });

    if (!_validSession || !PaymentApi.enabled) {
      setState(() {
        _loading = false;
        _error = 'Payment services are unavailable.';
      });

      return;
    }

    try {
      final config = await _api.getConfig();

      if (config['enabled'] != true ||
          config['currency'] != 'PHP' ||
          config['supportedCity'] != 'Oroquieta City') {
        throw StateError('Payment services unavailable.');
      }

      final payment = await _repository.getPayment(widget.paymentId);

      if (!mounted || version != _loadVersion || !_validSession) {
        return;
      }

      if (payment == null ||
          !payment.isValid ||
          payment.renterId != widget.currentUserId) {
        throw StateError('Payment unavailable.');
      }

      setState(() {
        _payment = payment;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || version != _loadVersion) {
        return;
      }

      setState(() {
        _payment = null;
        _loading = false;
        _error = 'Unable to retrieve payment details.';
      });
    }
  }

  String _date(DateTime? value) {
    if (value == null) return 'Not available';

    final philippineTime = value.toUtc().add(const Duration(hours: 8));

    return '${DateFormat('MMM d, yyyy - h:mm a').format(philippineTime)} PHT';
  }

  Color _statusColor(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.pending:
        return _warning;

      case PaymentStatus.submitted:
        return const Color(0xFF80B7E8);

      case PaymentStatus.verified:
        return _success;

      case PaymentStatus.rejected:
        return _danger;

      case PaymentStatus.cancelled:
      case PaymentStatus.unknown:
        return _muted;
    }
  }

  IconData _statusIcon(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.pending:
        return Icons.schedule;

      case PaymentStatus.submitted:
        return Icons.hourglass_empty;

      case PaymentStatus.verified:
        return Icons.check_circle_outline;

      case PaymentStatus.rejected:
        return Icons.error_outline;

      case PaymentStatus.cancelled:
        return Icons.cancel_outlined;

      case PaymentStatus.unknown:
        return Icons.help_outline;
    }
  }

  Future<void> _openSubmission() async {
    final payment = _payment;

    if (_opening ||
        !_validSession ||
        !PaymentApi.enabled ||
        payment == null ||
        payment.renterId != widget.currentUserId ||
        ![
          PaymentStatus.pending,
          PaymentStatus.rejected,
        ].contains(payment.status)) {
      return;
    }

    setState(() {
      _opening = true;
    });

    try {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PaymentSubmissionScreen(
            payment: payment,
            currentUserId: widget.currentUserId,
            isSuspended: widget.isSuspended,
          ),
        ),
      );

      if (mounted && _validSession) {
        await _loadPayment();
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  Future<void> _openReceipt() async {
    final payment = _payment;

    if (_opening ||
        !_validSession ||
        payment == null ||
        !payment.hasReceipt ||
        widget.onOpenReceipt == null) {
      return;
    }

    setState(() {
      _opening = true;
    });

    try {
      await widget.onOpenReceipt!(payment.receiptId);
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open receipt.')));
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 14),
      child: Text(
        title,
        style: const TextStyle(
          color: _ivory,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _panel(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _detail(String label, String value, {Color color = _ivory}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(AppPayment payment) {
    final color = _statusColor(payment.status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_surface, _elevated],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PAYMENT DETAILS',
            style: TextStyle(
              color: _gold,
              fontSize: 10,
              letterSpacing: 2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              payment.formattedAmount,
              style: const TextStyle(
                color: _ivory,
                fontSize: 42,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            payment.type.label,
            style: const TextStyle(color: _ivory, fontSize: 18),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_statusIcon(payment.status), color: color, size: 18),
                const SizedBox(width: 8),
                Text(
                  payment.status.label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineItem({
    required String title,
    required String description,
    required IconData icon,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: const TextStyle(
                    color: _muted,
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

  Widget _timeline(AppPayment payment) {
    return _panel([
      _timelineItem(
        title: 'Bill created',
        description: _date(payment.createdAt),
        icon: Icons.receipt_long_outlined,
        color: _gold,
      ),

      if (payment.submittedAt != null)
        _timelineItem(
          title: 'Latest payment submission',
          description: _date(payment.submittedAt),
          icon: Icons.send_outlined,
          color: const Color(0xFF80B7E8),
        ),

      if (payment.status == PaymentStatus.pending)
        _timelineItem(
          title: 'Awaiting payment',
          description: 'Submit your payment details after paying.',
          icon: Icons.schedule,
          color: _warning,
        ),

      if (payment.status == PaymentStatus.submitted)
        _timelineItem(
          title: 'Awaiting owner verification',
          description: 'Your owner has not yet confirmed receipt.',
          icon: Icons.hourglass_empty,
          color: _warning,
        ),

      if (payment.status == PaymentStatus.verified)
        _timelineItem(
          title: 'Payment verified',
          description: _date(payment.verifiedAt),
          icon: Icons.check_circle_outline,
          color: _success,
        ),

      if (payment.status == PaymentStatus.rejected)
        _timelineItem(
          title: 'Payment rejected',
          description:
              '${_date(payment.updatedAt)}\n'
              '${payment.rejectionReason}',
          icon: Icons.error_outline,
          color: _danger,
        ),

      if (payment.status == PaymentStatus.cancelled)
        _timelineItem(
          title: 'Bill cancelled',
          description: _date(payment.updatedAt),
          icon: Icons.cancel_outlined,
          color: _muted,
        ),

      if (payment.hasReceipt)
        _timelineItem(
          title: 'Digital receipt available',
          description: 'A payment acknowledgment was generated.',
          icon: Icons.receipt_outlined,
          color: _success,
        ),
    ]);
  }

  Widget _notice(String message, {Color color = _gold}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 12, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(AppPayment payment) {
    final overdue = payment.isOverdueAt(DateTime.now());

    final canSubmit = [
      PaymentStatus.pending,
      PaymentStatus.rejected,
    ].contains(payment.status);

    return RefreshIndicator(
      color: _gold,
      onRefresh: _loadPayment,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          _header(payment),

          if (overdue) ...[
            const SizedBox(height: 16),
            _notice('This bill is past its due date.', color: _danger),
          ],

          _sectionTitle('Billing information'),

          _panel([
            _detail('Payment ID', payment.id),
            _detail('Property', payment.propertyTitle),
            _detail('Owner', payment.ownerName),
            _detail('Renter', payment.renterName),
            _detail('Payment type', payment.type.label),
            if (payment.billingPeriod.isNotEmpty)
              _detail('Billing period', payment.billingPeriod),
            _detail(
              'Due date',
              _date(payment.dueAt),
              color: overdue ? _danger : _ivory,
            ),
            _detail('Currency', 'PHP'),
            _detail('Amount', payment.formattedAmount, color: _gold),
          ]),

          _sectionTitle('Transaction information'),

          _panel([
            _detail(
              'Method',
              payment.method == PaymentMethod.unknown
                  ? 'Not submitted'
                  : payment.method.label,
            ),
            _detail(
              'Reference number',
              payment.referenceNumber.isEmpty
                  ? 'Not applicable'
                  : payment.referenceNumber,
            ),
            _detail('Submitted', _date(payment.submittedAt)),
            _detail('Verified', _date(payment.verifiedAt)),
            _detail('Last updated', _date(payment.updatedAt)),
          ]),

          _sectionTitle('Payment activity'),

          _timeline(payment),

          const SizedBox(height: 10),

          const Text(
            'Shows the latest recorded submission and '
            'current status, not the full audit history.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
          ),

          if (payment.hasReceipt) ...[
            _sectionTitle('Digital receipt'),

            _panel([
              const Icon(Icons.verified_outlined, color: _success, size: 32),
              const SizedBox(height: 12),
              const Text(
                'Payment acknowledgment available',
                style: TextStyle(color: _ivory, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _detail('Receipt ID', payment.receiptId),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _opening || widget.onOpenReceipt == null
                      ? null
                      : _openReceipt,
                  icon: const Icon(Icons.receipt_outlined),
                  label: const Text('View receipt'),
                ),
              ),
            ]),
          ],

          if (canSubmit) ...[
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _opening ? null : _openSubmission,
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _background,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.payments_outlined),
                label: Text(
                  payment.status == PaymentStatus.rejected
                      ? 'Resubmit payment'
                      : 'Submit payment details',
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),

          _notice(
            'VRent records manual payments. '
            'Verification means the owner has '
            'confirmed receipt of payment. '
            'It is not independent confirmation '
            'from a bank or payment provider.',
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _unavailable() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, color: _gold, size: 54),
            const SizedBox(height: 18),
            const Text(
              'Payment unavailable',
              style: TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Unable to access this payment.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.6),
            ),
            if (_validSession && PaymentApi.enabled) ...[
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: _loadPayment,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;

    if (!_validSession) {
      body = _unavailable();
    } else if (_loading) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else if (_payment == null) {
      body = _unavailable();
    } else {
      body = _content(_payment!);
    }

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _ivory,
        title: const Text('Payment details'),
        actions: [
          IconButton(
            tooltip: 'Refresh payment',
            onPressed: _loading || _opening ? null : _loadPayment,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}
