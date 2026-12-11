import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/app_payment.dart';
import '../models/payment_types.dart';
import '../services/payment_api.dart';

class PaymentReviewScreen extends StatefulWidget {
  final String paymentId;
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;

  const PaymentReviewScreen({
    super.key,
    required this.paymentId,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
  });

  @override
  State<PaymentReviewScreen> createState() => _PaymentReviewScreenState();
}

class _PaymentReviewScreenState extends State<PaymentReviewScreen> {
  static const _background = Color(0xFF081F19);
  static const _surface = Color(0xFF102E25);
  static const _border = Color(0xFF29483C);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _success = Color(0xFF55C995);
  static const _danger = Color(0xFFE57373);

  final _api = PaymentApi();
  final _db = FirebaseFirestore.instance;

  final _reasonController = TextEditingController();

  StreamSubscription<User?>? _authSubscription;

  AppPayment? _payment;

  Timestamp? _submissionVersion;

  String? _requestId;
  String? _decision;
  String? _lockedReason;
  String? _error;
  String? _resultStatus;

  bool _loading = true;
  bool _saving = false;
  bool _confirmed = false;
  bool _uncertain = false;

  int _generation = 0;

  bool get _validSession =>
      widget.isVerified &&
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _canReview =>
      _validSession &&
      PaymentApi.enabled &&
      _payment != null &&
      _payment!.isValid &&
      _payment!.ownerId == widget.currentUserId &&
      _payment!.status == PaymentStatus.submitted &&
      _submissionVersion != null &&
      _resultStatus == null;

  @override
  void initState() {
    super.initState();

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      if (user?.uid != widget.currentUserId) {
        _generation++;

        setState(() {
          _payment = null;
          _submissionVersion = null;
          _loading = false;
          _confirmed = false;
          _error = 'Your session has changed.';
        });
      }
    });

    _loadPayment();
  }

  @override
  void dispose() {
    _generation++;

    _authSubscription?.cancel();
    _reasonController.dispose();
    _api.dispose();

    super.dispose();
  }

  Future<void> _validateOwner() async {
    if (!_validSession || !PaymentApi.enabled) {
      throw StateError('Owner access unavailable.');
    }

    final profile = await _db
        .collection('users')
        .doc(widget.currentUserId)
        .get(const GetOptions(source: Source.server));

    final data = profile.data();

    if (!_validSession ||
        data == null ||
        data['role'] != 'owner' ||
        data['isVerified'] != true ||
        data['isSuspended'] != false) {
      throw StateError('Owner access unavailable.');
    }
  }

  Future<void> _loadPayment() async {
    if (_saving || _uncertain) return;

    final generation = ++_generation;

    setState(() {
      _loading = true;
      _payment = null;
      _submissionVersion = null;
      _confirmed = false;
      _error = null;
      _requestId = null;
      _decision = null;
      _lockedReason = null;
    });

    try {
      await _validateOwner();

      final config = await _api.getConfig();

      if (config['enabled'] != true ||
          config['manualPaymentsEnabled'] != true ||
          config['currency'] != 'PHP' ||
          config['city'] != 'Oroquieta City') {
        throw StateError('Payment review unavailable.');
      }

      final snapshot = await _db
          .collection('payments')
          .doc(widget.paymentId)
          .get(const GetOptions(source: Source.server));

      if (!mounted || generation != _generation || !_validSession) {
        return;
      }

      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        throw StateError('Payment unavailable.');
      }

      final payment = AppPayment.fromMap(snapshot.id, data);

      final submittedAt = data['submittedAt'];

      if (!payment.isValid ||
          payment.ownerId != widget.currentUserId ||
          payment.currency != 'PHP') {
        throw StateError('Payment access denied.');
      }

      if (payment.status == PaymentStatus.submitted &&
          submittedAt is! Timestamp) {
        throw StateError('Invalid submission version.');
      }

      setState(() {
        _payment = payment;

        _submissionVersion = submittedAt is Timestamp ? submittedAt : null;

        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      setState(() {
        _loading = false;
        _payment = null;
        _submissionVersion = null;

        _error = 'Unable to retrieve or validate this payment.';
      });
    }
  }

  String _date(DateTime? value) {
    if (value == null) return 'Not available';

    final time = value.toUtc().add(const Duration(hours: 8));

    return '${DateFormat('MMM d, yyyy - h:mm a').format(time)} PHT';
  }

  Future<bool> _confirmDecision(String decision, String reason) async {
    final payment = _payment!;

    final verifying = decision == 'verify';

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surface,
          title: Text(
            verifying ? 'Verify this payment?' : 'Reject this payment?',
            style: const TextStyle(color: _ivory),
          ),
          content: SingleChildScrollView(
            child: Text(
              'Renter: ${payment.renterName}\n'
              'Property: ${payment.propertyTitle}\n'
              'Amount: ${payment.formattedAmount}\n'
              'Method: ${payment.method.label}\n'
              'Reference: '
              '${payment.referenceNumber.isEmpty ? 'Not applicable' : payment.referenceNumber}\n\n'
              '${verifying ? 'Confirm that you have actually received the full payment. A digital payment acknowledgment will be generated.' : 'Rejection reason: $reason\n\nThe renter can correct and resubmit their payment details.'}',
              style: const TextStyle(color: _muted, height: 1.7),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: verifying ? _success : _danger,
                foregroundColor: _background,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(verifying ? 'Verify payment' : 'Reject payment'),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  Future<void> _review(String decision) async {
    if (_saving || !_canReview) return;

    if (decision != 'verify' && decision != 'reject') {
      return;
    }

    if (_uncertain && decision != _decision) {
      return;
    }

    if (decision == 'verify' && !_confirmed) {
      return;
    }

    final reason = _uncertain
        ? (_lockedReason ?? '')
        : _reasonController.text.trim();

    if (decision == 'reject' && (reason.isEmpty || reason.length > 500)) {
      setState(() {
        _error = 'Enter a rejection reason of 1-500 characters.';
      });

      return;
    }

    final payment = _payment!;
    final version = _submissionVersion!;
    final generation = _generation;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final confirmed = await _confirmDecision(decision, reason);

      if (!mounted) return;

      if (!confirmed || !_validSession || generation != _generation) {
        return;
      }

      await _validateOwner();

      if (!mounted || !_validSession || generation != _generation) {
        return;
      }

      _requestId ??= PaymentApi.createRequestId();

      _decision = decision;
      _lockedReason = decision == 'reject' ? reason : '';

      final Map<String, dynamic> result;

      if (decision == 'verify') {
        result = await _api.verifyPayment(
          paymentId: payment.id,
          requestId: _requestId!,
          expectedSubmittedAt: version,
        );
      } else {
        result = await _api.rejectPayment(
          paymentId: payment.id,
          requestId: _requestId!,
          expectedSubmittedAt: version,
          rejectionReason: reason,
        );
      }

      if (!mounted || !_validSession || generation != _generation) {
        return;
      }

      final expectedStatus = decision == 'verify' ? 'verified' : 'rejected';

      if (result['success'] != true ||
          result['paymentId'] != payment.id ||
          result['status'] != expectedStatus) {
        throw StateError('Review result could not be confirmed.');
      }

      if (decision == 'verify') {
        final receiptId = result['receiptId'];

        if (receiptId is! String || receiptId.isEmpty) {
          throw StateError('Receipt generation could not be confirmed.');
        }
      }

      setState(() {
        _uncertain = false;
        _resultStatus = expectedStatus;
      });
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      setState(() {
        _uncertain = _requestId != null;

        _error =
            'The review result could not be confirmed. '
            'The submission may have changed or the '
            'request may already have succeeded. '
            'Check the latest payment record before '
            'making another decision.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Widget _panel(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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

  Widget _detail(String label, String value) {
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
              style: const TextStyle(
                color: _ivory,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice(String message, {Color color = _gold}) {
    return Container(
      width: double.infinity,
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

  Widget _section(String title) {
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

  Widget _paymentHeader(AppPayment payment) {
    return _panel([
      const Text(
        'RENTER PAYMENT',
        style: TextStyle(
          color: _gold,
          fontSize: 10,
          letterSpacing: 2,
          fontWeight: FontWeight.w700,
        ),
      ),

      const SizedBox(height: 16),

      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          payment.formattedAmount,
          style: const TextStyle(
            color: _ivory,
            fontSize: 40,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      const SizedBox(height: 10),

      Text(
        payment.type.label,
        style: const TextStyle(color: _ivory, fontSize: 18),
      ),

      const SizedBox(height: 12),

      Text(
        payment.status.label,
        style: const TextStyle(color: _gold, fontWeight: FontWeight.w600),
      ),
    ]);
  }

  Widget _reviewForm(AppPayment payment) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'PAYMENT MANAGEMENT',
          style: TextStyle(
            color: _gold,
            letterSpacing: 2,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 10),

        const Text(
          'Review payment.',
          style: TextStyle(
            color: _ivory,
            fontFamily: 'Playfair Display',
            fontSize: 34,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 22),

        _paymentHeader(payment),

        _section('Billing information'),

        _panel([
          _detail('Payment ID', payment.id),
          _detail('Renter', payment.renterName),
          _detail('Property', payment.propertyTitle),
          _detail('Owner', payment.ownerName),
          _detail('Bill type', payment.type.label),

          if (payment.billingPeriod.isNotEmpty)
            _detail('Billing period', payment.billingPeriod),

          _detail('Due date', _date(payment.dueAt)),
          _detail('Amount', payment.formattedAmount),
        ]),

        _section('Submitted transaction'),

        _panel([
          _detail('Payment method', payment.method.label),

          _detail(
            'Reference number',
            payment.referenceNumber.isEmpty
                ? 'Not applicable'
                : payment.referenceNumber,
          ),

          _detail('Submitted at', _date(payment.submittedAt)),

          _detail('Currency', 'PHP'),
        ]),

        if (!_canReview) ...[
          const SizedBox(height: 20),

          _notice(
            'This payment is no longer awaiting review. '
            'Current status: ${payment.status.label}.',
          ),
        ],

        if (_canReview) ...[
          const SizedBox(height: 22),

          _notice(
            'Check your actual cash records, GCash, '
            'Maya, or bank transaction history. '
            'A reference number alone does not prove '
            'that funds were received.',
          ),

          _section('Verify payment'),

          CheckboxListTile(
            value: _confirmed,
            activeColor: _gold,
            checkColor: _background,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _saving || _uncertain
                ? null
                : (value) {
                    setState(() {
                      _confirmed = value ?? false;
                    });
                  },
            title: const Text(
              'I confirm that I have received the full '
              'payment from this renter.',
              style: TextStyle(color: _ivory, fontSize: 13, height: 1.5),
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  _saving ||
                      !_confirmed ||
                      (_uncertain && _decision != 'verify')
                  ? null
                  : () => _review('verify'),
              style: FilledButton.styleFrom(
                backgroundColor: _success,
                foregroundColor: _background,
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: Text(
                _uncertain && _decision == 'verify'
                    ? 'Retry same verification'
                    : 'Verify and issue receipt',
              ),
            ),
          ),

          _section('Reject payment'),

          TextField(
            controller: _reasonController,
            enabled: !_saving && !_uncertain,
            maxLength: 500,
            minLines: 3,
            maxLines: 5,
            style: const TextStyle(color: _ivory),
            decoration: InputDecoration(
              labelText: 'Rejection reason',
              hintText:
                  'Explain why the payment cannot '
                  'be verified.',
              filled: true,
              fillColor: _surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _saving || (_uncertain && _decision != 'reject')
                  ? null
                  : () => _review('reject'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _danger,
                side: const BorderSide(color: _danger),
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
              icon: const Icon(Icons.cancel_outlined),
              label: Text(
                _uncertain && _decision == 'reject'
                    ? 'Retry same rejection'
                    : 'Reject payment',
              ),
            ),
          ),
        ],

        if (_saving) ...[
          const SizedBox(height: 20),

          const Center(child: CircularProgressIndicator(color: _gold)),
        ],

        if (_error != null) ...[
          const SizedBox(height: 20),

          _notice(_error!, color: _danger),
        ],

        if (_uncertain) ...[
          const SizedBox(height: 14),

          OutlinedButton.icon(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Return to latest payment records'),
          ),
        ],

        const SizedBox(height: 30),
      ],
    );
  }

  Widget _completed() {
    final verified = _resultStatus == 'verified';

    final color = verified ? _success : _danger;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              verified ? Icons.check_circle_outline : Icons.cancel_outlined,
              color: color,
              size: 80,
            ),

            const SizedBox(height: 22),

            Text(
              verified ? 'Payment verified.' : 'Payment rejected.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ivory,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              verified
                  ? 'The payment has been verified '
                        'and its digital acknowledgment '
                        'has been generated.'
                  : 'The rejection has been recorded. '
                        'The renter can review the reason '
                        'and resubmit payment details.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.7),
            ),

            const SizedBox(height: 26),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _background,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Back to payments'),
              ),
            ),
          ],
        ),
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
              'Payment review unavailable',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              _error ?? 'You cannot review this payment.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.6),
            ),

            if (_validSession && PaymentApi.enabled && !_uncertain) ...[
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
    } else if (_resultStatus != null) {
      body = _completed();
    } else if (_loading) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else if (_payment == null) {
      body = _unavailable();
    } else {
      body = _reviewForm(_payment!);
    }

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: _ivory,
          title: const Text('Review payment'),
          automaticallyImplyLeading: !_saving,
          actions: [
            IconButton(
              tooltip: 'Refresh payment',
              onPressed:
                  _saving || _loading || _uncertain || _resultStatus != null
                  ? null
                  : _loadPayment,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(child: body),
      ),
    );
  }
}
