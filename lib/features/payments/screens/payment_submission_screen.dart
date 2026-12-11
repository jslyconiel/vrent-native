import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_payment.dart';
import '../models/payment_types.dart';
import '../repositories/payment_repository.dart';
import '../services/payment_api.dart';

class PaymentSubmissionScreen extends StatefulWidget {
  final AppPayment payment;
  final String currentUserId;
  final bool isSuspended;

  const PaymentSubmissionScreen({
    super.key,
    required this.payment,
    required this.currentUserId,
    this.isSuspended = false,
  });

  @override
  State<PaymentSubmissionScreen> createState() =>
      _PaymentSubmissionScreenState();
}

class _PaymentSubmissionScreenState extends State<PaymentSubmissionScreen> {
  static const _background = Color(0xFF081F19);
  static const _surface = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _border = Color(0xFF29483C);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _danger = Color(0xFFE57373);
  static const _success = Color(0xFF55C995);

  final _formKey = GlobalKey<FormState>();

  final _referenceController = TextEditingController();

  final _api = PaymentApi();

  final _repository = PaymentRepository();

  StreamSubscription<User?>? _authSubscription;

  AppPayment? _payment;

  PaymentMethod? _method;

  String? _requestId;
  String? _error;

  bool _loading = true;
  bool _submitting = false;
  bool _confirmed = false;
  bool _completed = false;
  bool _uncertain = false;

  bool get _validSession =>
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _eligible {
    final payment = _payment;

    return PaymentApi.enabled &&
        _validSession &&
        payment != null &&
        payment.isValid &&
        payment.renterId == widget.currentUserId &&
        (payment.status == PaymentStatus.pending ||
            payment.status == PaymentStatus.rejected);
  }

  bool get _requiresReference =>
      _method != null && _method != PaymentMethod.cash;

  @override
  void initState() {
    super.initState();

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      if (user?.uid != widget.currentUserId) {
        setState(() {
          _payment = null;
          _error = 'Your session has changed.';
        });
      }
    });

    _loadPayment();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _referenceController.dispose();
    _api.dispose();

    super.dispose();
  }

  Future<void> _loadPayment() async {
    if (!_validSession || !PaymentApi.enabled) {
      setState(() {
        _loading = false;
        _error = 'Payment services are unavailable.';
      });

      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final config = await _api.getConfig();

      if (config['enabled'] != true ||
          config['manualPaymentsEnabled'] != true ||
          config['currency'] != 'PHP' ||
          config['supportedCity'] != 'Oroquieta City') {
        throw StateError('Payment services unavailable.');
      }

      final payment = await _repository.getPayment(widget.payment.id);

      if (!mounted || !_validSession) return;

      if (payment == null ||
          !payment.isValid ||
          payment.renterId != widget.currentUserId) {
        throw StateError('Payment unavailable.');
      }

      setState(() {
        _payment = payment;
        _loading = false;

        if (!_uncertain &&
            payment.status == PaymentStatus.rejected &&
            payment.method != PaymentMethod.unknown) {
          _method = payment.method;

          _referenceController.text = payment.referenceNumber;
        }
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Unable to load payment details.';
      });
    }
  }

  IconData _methodIcon(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return Icons.payments_outlined;

      case PaymentMethod.gcash:
        return Icons.phone_android;

      case PaymentMethod.maya:
        return Icons.account_balance_wallet_outlined;

      case PaymentMethod.bankTransfer:
        return Icons.account_balance_outlined;

      case PaymentMethod.unknown:
        return Icons.payment;
    }
  }

  String _methodDescription(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return 'Cash paid directly to your owner';

      case PaymentMethod.gcash:
        return 'Payment through the GCash app';

      case PaymentMethod.maya:
        return 'Payment through the Maya app';

      case PaymentMethod.bankTransfer:
        return 'Payment through your bank';

      case PaymentMethod.unknown:
        return '';
    }
  }

  void _selectMethod(PaymentMethod method) {
    if (_submitting || _uncertain) return;

    setState(() {
      _method = method;
      _requestId = null;
      _confirmed = false;
      _error = null;

      _referenceController.clear();
    });
  }

  String? _validateReference(String? value) {
    if (!_requiresReference) return null;

    final reference = value?.trim() ?? '';

    if (reference.length < 4 || reference.length > 150) {
      return 'Enter a valid reference number.';
    }

    if (!RegExp(r'^[A-Za-z0-9 -]+$').hasMatch(reference)) {
      return 'Use letters, numbers, spaces or hyphens.';
    }

    if (reference.replaceAll(RegExp(r'[ -]'), '').length < 4) {
      return 'Enter a valid reference number.';
    }

    return null;
  }

  Future<bool> _confirmSubmission() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surface,
          title: const Text(
            'Confirm payment details',
            style: TextStyle(color: _ivory),
          ),
          content: Text(
            'You are submitting '
            '${_payment!.formattedAmount} '
            'through ${_method!.label}.\n\n'
            'Only submit if you have already paid '
            'your boarding house owner. '
            'Your payment will remain unverified '
            'until the owner confirms receipt.',
            style: const TextStyle(color: _muted, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _background,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  Future<void> _submit() async {
    if (_submitting || !_eligible || !_confirmed || _method == null) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final confirmed = await _confirmSubmission();

    if (!mounted) return;

    if (!confirmed || !_eligible) {
      setState(() {
        _submitting = false;
      });

      return;
    }

    _requestId ??= PaymentApi.createRequestId();

    try {
      final result = await _api.submitPayment(
        paymentId: _payment!.id,
        requestId: _requestId!,
        method: _method!,
        referenceNumber: _requiresReference
            ? _referenceController.text.trim()
            : '',
      );

      if (!mounted) return;

      if (!_validSession) {
        setState(() {
          _submitting = false;
          _payment = null;
          _error = 'Your session has changed.';
        });

        return;
      }

      if (result['status'] != 'submitted' &&
          result['alreadySubmitted'] != true) {
        throw const PaymentApiException('Refresh your payment records.');
      }

      setState(() {
        _submitting = false;
        _uncertain = false;
        _completed = true;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _submitting = false;
        _uncertain = true;

        _error =
            'The submission result could not be confirmed. '
            'Refresh your payment record before retrying. '
            'Your original request ID will be retained.';
      });
    }
  }

  Widget _methodCard(PaymentMethod method) {
    final selected = _method == method;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _submitting || _uncertain ? null : () => _selectMethod(method),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? _elevated : _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? _gold : _border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_methodIcon(method), color: _gold),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      method.label,
                      style: const TextStyle(
                        color: _ivory,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _methodDescription(method),
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? _gold : _muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notice(
    String message, {
    Color color = _gold,
    IconData icon = Icons.info_outline,
  }) {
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
          Icon(icon, color: color, size: 20),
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

  Widget _paymentSummary(AppPayment payment) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PAYMENT AMOUNT',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            payment.formattedAmount,
            style: const TextStyle(
              color: _ivory,
              fontSize: 38,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            payment.type.label,
            style: const TextStyle(
              color: _ivory,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(payment.propertyTitle, style: const TextStyle(color: _muted)),
          const SizedBox(height: 6),
          Text(
            'Payable to ${payment.ownerName}',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
          if (payment.billingPeriod.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Billing period: ${payment.billingPeriod}',
              style: const TextStyle(color: _gold, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _successScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_outline, size: 82, color: _success),
            const SizedBox(height: 24),
            const Text(
              'Submission recorded.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ivory,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Your payment details have been recorded. '
              'Check your payment history for the '
              'latest verification status.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, height: 1.7),
            ),
            const SizedBox(height: 28),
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

  Widget _unavailableScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, color: _gold, size: 54),
            const SizedBox(height: 20),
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
              _error ??
                  'This payment is no longer eligible '
                      'for submission.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.6),
            ),
            const SizedBox(height: 20),
            if (_validSession && PaymentApi.enabled)
              OutlinedButton(
                onPressed: _loadPayment,
                child: const Text('Refresh payment'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go back'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _submissionForm() {
    final payment = _payment!;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'SECURE PAYMENT RECORD',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Submit payment.',
            style: TextStyle(
              color: _ivory,
              fontFamily: 'Playfair Display',
              fontSize: 34,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 22),

          _paymentSummary(payment),

          if (payment.status == PaymentStatus.rejected) ...[
            const SizedBox(height: 16),
            _notice(
              'Previous submission rejected: '
              '${payment.rejectionReason}',
              color: _danger,
              icon: Icons.error_outline,
            ),
          ],

          const SizedBox(height: 20),

          _notice(
            'VRent does not transfer money. '
            'Pay your owner using your agreed '
            'payment arrangement before submitting '
            'your payment details.',
          ),

          const SizedBox(height: 28),

          const Text(
            'Payment method',
            style: TextStyle(
              color: _ivory,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 14),

          _methodCard(PaymentMethod.cash),
          _methodCard(PaymentMethod.gcash),
          _methodCard(PaymentMethod.maya),
          _methodCard(PaymentMethod.bankTransfer),

          if (_requiresReference) ...[
            const SizedBox(height: 18),
            TextFormField(
              controller: _referenceController,
              enabled: !_submitting && !_uncertain,
              maxLength: 150,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(color: _ivory),
              validator: _validateReference,
              onChanged: (_) {
                setState(() {
                  _requestId = null;
                  _confirmed = false;
                  _error = null;
                });
              },
              decoration: InputDecoration(
                labelText: 'Transaction reference',
                hintText: 'Enter your reference number',
                prefixIcon: const Icon(Icons.tag, color: _gold),
                filled: true,
                fillColor: _surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const Text(
              'Use the reference from your completed '
              'transaction. Never enter your PIN, '
              'password, or OTP.',
              style: TextStyle(color: _muted, fontSize: 12, height: 1.5),
            ),
          ],

          const SizedBox(height: 20),

          CheckboxListTile(
            value: _confirmed,
            activeColor: _gold,
            checkColor: _background,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _submitting || _uncertain
                ? null
                : (value) {
                    setState(() {
                      _confirmed = value ?? false;
                    });
                  },
            title: const Text(
              'I confirm that I have already made '
              'this payment and the details are correct.',
              style: TextStyle(color: _ivory, fontSize: 13, height: 1.5),
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 14),
            _notice(_error!, color: _danger, icon: Icons.error_outline),
          ],

          const SizedBox(height: 20),

          if (_uncertain)
            OutlinedButton.icon(
              onPressed: _submitting ? null : _loadPayment,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh payment record'),
            ),

          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  _submitting || !_eligible || !_confirmed || _method == null
                  ? null
                  : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _background,
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(
                _submitting
                    ? 'Submitting...'
                    : _uncertain
                    ? 'Retry same submission'
                    : payment.status == PaymentStatus.rejected
                    ? 'Resubmit payment'
                    : 'Submit payment details',
              ),
            ),
          ),

          const SizedBox(height: 16),

          const Text(
            'A digital payment acknowledgment will '
            'be available after owner verification.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 12, height: 1.5),
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;

    if (!_validSession) {
      body = _unavailableScreen();
    } else if (_completed) {
      body = _successScreen();
    } else if (_loading) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else if (!_eligible) {
      body = _unavailableScreen();
    } else {
      body = _submissionForm();
    }

    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: _ivory,
          title: const Text('Payment submission'),
          automaticallyImplyLeading: !_submitting,
        ),
        body: SafeArea(child: body),
      ),
    );
  }
}
