import 'payment_details_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../models/app_payment.dart';
import '../models/payment_types.dart';
import '../repositories/payment_repository.dart';
import '../services/payment_api.dart';

class RenterPaymentsScreen extends StatefulWidget {
  final String currentUserId;
  final bool isSuspended;

  final Future<void> Function(AppPayment payment)? onSubmitPayment;

  final Future<void> Function(String receiptId)? onOpenReceipt;

  const RenterPaymentsScreen({
    super.key,
    required this.currentUserId,
    this.isSuspended = false,
    this.onSubmitPayment,
    this.onOpenReceipt,
  });

  @override
  State<RenterPaymentsScreen> createState() => _RenterPaymentsScreenState();
}

class _RenterPaymentsScreenState extends State<RenterPaymentsScreen> {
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

  final PaymentRepository _repository = PaymentRepository();

  final PaymentApi _api = PaymentApi();

  Stream<List<AppPayment>>? _payments;

  PaymentStatus? _filter;

  int _limit = 50;

  bool _checking = true;
  bool _available = false;

  String? _error;

  bool get _validSession =>
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant RenterPaymentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isSuspended != widget.isSuspended) {
      _connect();
    }
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final userId = widget.currentUserId;

    setState(() {
      _checking = true;
      _available = false;
      _payments = null;
      _error = null;
    });

    if (!_validSession || !PaymentApi.enabled) {
      if (!mounted) return;

      setState(() {
        _checking = false;
      });

      return;
    }

    try {
      final config = await _api.getConfig();

      if (!mounted || widget.currentUserId != userId || !_validSession) {
        return;
      }

      if (config['enabled'] != true ||
          config['manualPaymentsEnabled'] != true ||
          config['currency'] != 'PHP' ||
          config['supportedCity'] != 'Oroquieta City') {
        throw StateError('Payment service unavailable.');
      }

      setState(() {
        _available = true;
        _checking = false;

        _payments = _repository.watchRenterPayments(limit: _limit);
      });
    } catch (_) {
      if (!mounted || widget.currentUserId != userId) {
        return;
      }

      setState(() {
        _checking = false;
        _error = 'Payment services are currently unavailable.';
      });
    }
  }

  String _money(int centavos) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '\u20B1',
      decimalDigits: 2,
    ).format(centavos / 100);
  }

  String _date(DateTime? value) {
    if (value == null) return 'Not specified';

    return DateFormat('MMM d, yyyy').format(value.toLocal());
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

  void _loadMore() {
    if (_limit >= 200 || !_validSession) return;

    setState(() {
      _limit = (_limit + 50).clamp(50, 200).toInt();

      _payments = _repository.watchRenterPayments(limit: _limit);
    });
  }

  Widget _summaryCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 16),
          Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 23,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(List<AppPayment> payments) {
    final outstanding = PaymentRepository.loadedOutstandingTotal(payments);

    final verified = PaymentRepository.loadedVerifiedTotal(payments);

    final overdue = PaymentRepository.loadedOverdueTotal(payments);

    final submitted = payments
        .where((payment) => payment.status == PaymentStatus.submitted)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                label: 'Outstanding',
                value: _money(outstanding),
                icon: Icons.account_balance_wallet_outlined,
                color: _gold,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                label: 'Verified payments',
                value: _money(verified),
                icon: Icons.check_circle_outline,
                color: _success,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                label: 'Overdue',
                value: _money(overdue),
                icon: Icons.schedule,
                color: _danger,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                label: 'Awaiting verification',
                value: '$submitted',
                icon: Icons.hourglass_empty,
                color: _warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Summary of ${payments.length} loaded records. '
          'This may not represent your complete balance.',
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _statusBadge(PaymentStatus status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _paymentCard(AppPayment payment) {
    final overdue = payment.isOverdueAt(DateTime.now());

    final canSubmit =
        payment.status == PaymentStatus.pending ||
        payment.status == PaymentStatus.rejected;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: overdue ? _danger.withValues(alpha: 0.4) : _border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _elevated,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.receipt_long_outlined, color: _gold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.type.label,
                      style: const TextStyle(
                        color: _ivory,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      payment.propertyTitle,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              _statusBadge(payment.status),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            _money(payment.amountCentavos),
            style: const TextStyle(
              color: _ivory,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _detailRow('Owner', payment.ownerName),
          if (payment.billingPeriod.isNotEmpty)
            _detailRow('Billing period', payment.billingPeriod),
          _detailRow(
            'Due date',
            _date(payment.dueAt),
            valueColor: overdue ? _danger : _ivory,
          ),
          if (payment.method != PaymentMethod.unknown)
            _detailRow('Payment method', payment.method.label),
          if (payment.status == PaymentStatus.verified)
            _detailRow('Verified on', _date(payment.verifiedAt)),
          if (overdue) ...[
            const SizedBox(height: 10),
            const Text(
              'This payment is past its due date.',
              style: TextStyle(color: _danger, fontSize: 12),
            ),
          ],
          if (payment.status == PaymentStatus.rejected &&
              payment.rejectionReason.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Reason: ${payment.rejectionReason}',
                style: const TextStyle(color: _danger, fontSize: 12),
              ),
            ),
          ],
          if (payment.status == PaymentStatus.submitted) ...[
            const SizedBox(height: 14),
            const Text(
              'Your payment details are awaiting '
              'confirmation from the owner.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: !_validSession
                  ? null
                  : () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PaymentDetailsScreen(
                            paymentId: payment.id,
                            currentUserId: widget.currentUserId,
                            isSuspended: widget.isSuspended,
                            onOpenReceipt: widget.onOpenReceipt,
                          ),
                        ),
                      );

                      if (mounted && _validSession) {
                        await _connect();
                      }
                    },
              icon: const Icon(Icons.info_outline),
              label: const Text('View payment details'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _gold,
                side: const BorderSide(color: _border),
              ),
            ),
          ),
          if (canSubmit) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.onSubmitPayment == null || !_validSession
                    ? null
                    : () async {
                        await widget.onSubmitPayment!(payment);
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _background,
                  padding: const EdgeInsets.symmetric(vertical: 14),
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
          if (payment.hasReceipt) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.onOpenReceipt == null || !_validSession
                    ? null
                    : () async {
                        await widget.onOpenReceipt!(payment.receiptId);
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: _gold,
                  side: const BorderSide(color: _gold),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.receipt_outlined),
                label: const Text('View digital receipt'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {Color valueColor = _ivory}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final statuses = <PaymentStatus?>[
      null,
      PaymentStatus.pending,
      PaymentStatus.submitted,
      PaymentStatus.verified,
      PaymentStatus.rejected,
      PaymentStatus.cancelled,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: statuses.map((status) {
          final selected = _filter == status;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(status?.label ?? 'All'),
              selected: selected,
              selectedColor: _gold,
              backgroundColor: _surface,
              checkmarkColor: _background,
              labelStyle: TextStyle(
                color: selected ? _background : _muted,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(color: selected ? _gold : _border),
              onSelected: (_) {
                setState(() {
                  _filter = status;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String description,
    bool retry = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _gold, size: 54),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.6),
            ),
            if (retry) ...[
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: _connect,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _content(List<AppPayment> payments) {
    final filtered = payments.where((payment) {
      return _filter == null || payment.status == _filter;
    }).toList();

    return RefreshIndicator(
      color: _gold,
      onRefresh: _connect,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'YOUR FINANCIAL SPACE',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Payments.',
            style: TextStyle(
              color: _ivory,
              fontFamily: 'Playfair Display',
              fontSize: 36,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Manage your rental bills and keep track '
            'of every payment.',
            style: TextStyle(color: _muted, height: 1.5),
          ),
          const SizedBox(height: 24),
          _summary(payments),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _elevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _border),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: _gold),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'VRent records manual payments. '
                    'Money is transferred outside the app '
                    'and confirmed by your boarding '
                    'house owner.',
                    style: TextStyle(color: _muted, fontSize: 12, height: 1.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Payment history',
            style: TextStyle(
              color: _ivory,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          _filters(),
          const SizedBox(height: 18),
          if (filtered.isEmpty)
            _message(
              icon: Icons.receipt_long_outlined,
              title: 'No matching payments',
              description:
                  'Your matching rental bills will '
                  'appear here.',
            )
          else
            ...filtered.map(_paymentCard),
          if (payments.length >= _limit && _limit < 200)
            OutlinedButton(
              onPressed: _loadMore,
              child: const Text('Load more payments'),
            ),
          if (payments.length >= 200)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Showing the latest 200 records.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (!_validSession) {
      return _message(
        icon: Icons.lock_outline,
        title: 'Access unavailable',
        description: 'Your account cannot access payments.',
      );
    }

    if (_checking) {
      return const Center(child: CircularProgressIndicator(color: _gold));
    }

    if (_error != null) {
      return _message(
        icon: Icons.cloud_off_outlined,
        title: 'Unable to connect',
        description: _error!,
        retry: true,
      );
    }

    if (!_available || _payments == null) {
      return _message(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Payments coming soon',
        description:
            'Rental bills, payment tracking, and '
            'digital receipts will be available '
            'once payment services are enabled.',
      );
    }

    return StreamBuilder<List<AppPayment>>(
      key: ValueKey('${widget.currentUserId}:$_limit'),
      stream: _payments,
      builder: (context, snapshot) {
        if (!_validSession) {
          return const SizedBox.shrink();
        }

        if (snapshot.hasError) {
          return _message(
            icon: Icons.error_outline,
            title: 'Unable to load payments',
            description: 'Please refresh and try again.',
            retry: true,
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: _gold));
        }

        return _content(snapshot.data!);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        return Scaffold(
          backgroundColor: _background,
          appBar: AppBar(
            backgroundColor: _background,
            foregroundColor: _ivory,
            title: const Text('Payments'),
            actions: [
              IconButton(
                tooltip: 'Refresh payments',
                onPressed: _checking ? null : _connect,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: SafeArea(child: _buildBody()),
        );
      },
    );
  }
}
