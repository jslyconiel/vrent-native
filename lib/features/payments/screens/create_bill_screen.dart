import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/payment_types.dart';
import '../models/payment_money.dart';
import '../services/payment_api.dart';

class _BillTenant {
  final String bookingId;
  final String renterId;
  final String renterName;
  final String propertyId;
  final String propertyTitle;

  const _BillTenant({
    required this.bookingId,
    required this.renterId,
    required this.renterName,
    required this.propertyId,
    required this.propertyTitle,
  });
}

class CreateBillScreen extends StatefulWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;

  const CreateBillScreen({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
  });

  @override
  State<CreateBillScreen> createState() => _CreateBillScreenState();
}

class _CreateBillScreenState extends State<CreateBillScreen> {
  static const _background = Color(0xFF081F19);
  static const _surface = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _border = Color(0xFF29483C);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _danger = Color(0xFFE57373);

  final _formKey = GlobalKey<FormState>();

  final _amountController = TextEditingController();
  final _periodController = TextEditingController();

  final _api = PaymentApi();
  final _db = FirebaseFirestore.instance;

  List<_BillTenant> _tenants = [];

  _BillTenant? _selectedTenant;

  PaymentType _type = PaymentType.monthlyRent;

  DateTime? _dueDate;

  String? _requestId;
  String? _error;

  bool _loading = true;
  bool _available = false;
  bool _saving = false;
  bool _uncertain = false;

  bool get _validSession =>
      widget.isVerified &&
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _editable => !_saving && !_uncertain && _available;

  DateTime get _philippineNow =>
      DateTime.now().toUtc().add(const Duration(hours: 8));

  @override
  void initState() {
    super.initState();

    _periodController.text = DateFormat('yyyy-MM').format(_philippineNow);

    _loadTenants();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _periodController.dispose();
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

  Future<void> _loadTenants() async {
    setState(() {
      _loading = true;
      _available = false;
      _error = null;
      _tenants = [];
      _selectedTenant = null;
    });

    try {
      await _validateOwner();

      final config = await _api.getConfig();

      if (config['enabled'] != true ||
          config['manualPaymentsEnabled'] != true ||
          config['currency'] != 'PHP' ||
          config['supportedCity'] != 'Oroquieta City') {
        throw StateError('Billing unavailable.');
      }

      final bookings = await _db
          .collection('booking_requests')
          .where('ownerId', isEqualTo: widget.currentUserId)
          .where('status', isEqualTo: 'active')
          .limit(201)
          .get(const GetOptions(source: Source.server));

      if (bookings.docs.length > 200) {
        throw StateError('Tenant list exceeds the supported limit.');
      }

      final tenants = <_BillTenant>[];

      final properties = <String, Map<String, dynamic>?>{};

      for (final booking in bookings.docs) {
        if (!mounted || !_validSession) return;

        final data = booking.data();

        final renterId = data['renterId'];
        final renterName = data['renterName'];
        final propertyId = data['roomId'];

        if (renterId is! String ||
            renterId.isEmpty ||
            renterId == widget.currentUserId ||
            renterName is! String ||
            renterName.trim().isEmpty ||
            propertyId is! String ||
            propertyId.isEmpty) {
          continue;
        }

        if (!properties.containsKey(propertyId)) {
          final property = await _db
              .collection('rooms')
              .doc(propertyId)
              .get(const GetOptions(source: Source.server));

          properties[propertyId] = property.data();
        }

        final property = properties[propertyId];

        if (property == null ||
            property['ownerId'] != widget.currentUserId ||
            property['city'] != 'Oroquieta City' ||
            property['isRestricted'] != false) {
          continue;
        }

        final title = property['title'];

        if (title is! String || title.trim().isEmpty) {
          continue;
        }

        tenants.add(
          _BillTenant(
            bookingId: booking.id,
            renterId: renterId,
            renterName: renterName,
            propertyId: propertyId,
            propertyTitle: title,
          ),
        );
      }

      tenants.sort(
        (a, b) =>
            a.renterName.toLowerCase().compareTo(b.renterName.toLowerCase()),
      );

      if (!mounted || !_validSession) return;

      setState(() {
        _tenants = tenants;
        _available = true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _available = false;
        _error =
            'Unable to load eligible tenants or '
            'connect to billing services.';
      });
    }
  }

  int? _amountCentavos() {
    final text = _amountController.text.trim();

    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text)) {
      return null;
    }

    final parts = text.split('.');

    final pesos = int.tryParse(parts.first);

    if (pesos == null) return null;

    final cents = parts.length == 2
        ? int.tryParse(parts[1].padRight(2, '0'))
        : 0;

    if (cents == null) return null;

    final amount = pesos * 100 + cents;

    if (!PaymentMoney.isValidAmount(amount)) {
      return null;
    }

    return amount;
  }

  String _money(int centavos) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '\u20B1',
      decimalDigits: 2,
    ).format(centavos / 100);
  }

  DateTime? _dueAtUtc() {
    final date = _dueDate;

    if (date == null) return null;

    return DateTime.utc(
      date.year,
      date.month,
      date.day,
      23,
      59,
      59,
      999,
    ).subtract(const Duration(hours: 8));
  }

  void _resetRequest() {
    _requestId = null;
    _error = null;
  }

  Future<void> _pickDueDate() async {
    if (!_editable) return;

    final now = _philippineNow;

    final today = DateTime(now.year, now.month, now.day);

    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today.add(const Duration(days: 7)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );

    if (!mounted || selected == null) return;

    setState(() {
      _dueDate = selected;
      _resetRequest();
    });
  }

  Future<bool> _confirmBill(int amount) async {
    final tenant = _selectedTenant!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surface,
          title: const Text(
            'Confirm rental bill',
            style: TextStyle(color: _ivory),
          ),
          content: Text(
            'Renter: ${tenant.renterName}\n'
            'Property: ${tenant.propertyTitle}\n'
            'Type: ${_type.label}\n'
            'Amount: ${_money(amount)}\n'
            'Due: ${DateFormat('MMM d, yyyy').format(_dueDate!)}\n\n'
            'Confirm that this charge matches your '
            'agreed tenancy terms.',
            style: const TextStyle(color: _muted, height: 1.7),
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
              child: const Text('Create bill'),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  Future<void> _createBill() async {
    if (_saving || !_available || !_validSession || _selectedTenant == null) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final amount = _amountCentavos();
    final dueAt = _dueAtUtc();

    if (amount == null ||
        dueAt == null ||
        !dueAt.isAfter(DateTime.now().toUtc())) {
      setState(() {
        _error = 'Enter a valid amount and due date.';
      });

      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final confirmed = await _confirmBill(amount);

    if (!mounted) return;

    if (!confirmed || !_validSession) {
      setState(() {
        _saving = false;
      });

      return;
    }

    try {
      await _validateOwner();

      if (!mounted || !_validSession) return;

      _requestId ??= PaymentApi.createRequestId();

      final result = await _api.createBill(
        bookingId: _selectedTenant!.bookingId,
        requestId: _requestId!,
        amountCentavos: amount,
        type: _type,
        dueAt: dueAt,
        billingPeriod: _periodController.text.trim(),
      );

      if (!mounted) return;

      if (!_validSession) {
        setState(() {
          _saving = false;
          _available = false;
          _error = 'Your session has changed.';
        });

        return;
      }

      final paymentId = result['paymentId'];

      if (result['success'] != true ||
          paymentId is! String ||
          paymentId.isEmpty) {
        throw StateError('Bill creation could not be confirmed.');
      }

      setState(() {
        _saving = false;
        _uncertain = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['alreadyCreated'] == true
                ? 'Existing bill confirmed.'
                : 'Rental bill created successfully.',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _saving = false;
        _uncertain = _requestId != null;

        _error =
            'Bill creation could not be confirmed. '
            'Check your payment records before '
            'creating another bill. Retrying here '
            'uses the same request ID.';
      });
    }
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: _ivory,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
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

  Widget _tenantSummary() {
    final tenant = _selectedTenant;

    if (tenant == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _elevated,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.person_outline, color: _gold),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tenant.renterName,
                  style: const TextStyle(
                    color: _ivory,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  tenant.propertyTitle,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Active tenancy',
                  style: TextStyle(color: Color(0xFF55C995), fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'PROPERTY BILLING',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Create a bill.',
            style: TextStyle(
              color: _ivory,
              fontFamily: 'Playfair Display',
              fontSize: 36,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Generate a rental payment request '
            'for an active tenant.',
            style: TextStyle(color: _muted, height: 1.5),
          ),

          _section('Select tenant'),

          DropdownButtonFormField<_BillTenant>(
            initialValue: _selectedTenant,
            isExpanded: true,
            dropdownColor: _surface,
            decoration: const InputDecoration(
              labelText: 'Active tenant',
              prefixIcon: Icon(Icons.person_outline),
              border: OutlineInputBorder(),
            ),
            items: _tenants
                .map(
                  (tenant) => DropdownMenuItem<_BillTenant>(
                    value: tenant,
                    child: Text(
                      '${tenant.renterName} - '
                      '${tenant.propertyTitle}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: !_editable
                ? null
                : (tenant) {
                    setState(() {
                      _selectedTenant = tenant;
                      _resetRequest();
                    });
                  },
            validator: (tenant) =>
                tenant == null ? 'Select an active tenant.' : null,
          ),

          _tenantSummary(),

          _section('Bill information'),

          DropdownButtonFormField<PaymentType>(
            initialValue: _type,
            isExpanded: true,
            dropdownColor: _surface,
            decoration: const InputDecoration(
              labelText: 'Bill type',
              prefixIcon: Icon(Icons.receipt_long_outlined),
              border: OutlineInputBorder(),
            ),
            items: PaymentType.values
                .where((type) => type != PaymentType.unknown)
                .map(
                  (type) => DropdownMenuItem<PaymentType>(
                    value: type,
                    child: Text(type.label),
                  ),
                )
                .toList(),
            onChanged: !_editable
                ? null
                : (type) {
                    if (type == null) return;

                    setState(() {
                      _type = type;

                      _periodController.text = type == PaymentType.monthlyRent
                          ? DateFormat('yyyy-MM').format(_philippineNow)
                          : '';

                      _resetRequest();
                    });
                  },
          ),

          const SizedBox(height: 16),

          TextFormField(
            controller: _amountController,
            enabled: _editable,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              color: _ivory,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(
              labelText: 'Amount in Philippine pesos',
              prefixText: 'PHP ',
              hintText: '0.00',
              border: OutlineInputBorder(),
            ),
            validator: (_) => _amountCentavos() == null
                ? 'Enter a valid positive amount.'
                : null,
            onChanged: (_) => setState(_resetRequest),
          ),

          const SizedBox(height: 16),

          TextFormField(
            controller: _periodController,
            enabled: _editable,
            maxLength: 7,
            decoration: const InputDecoration(
              labelText: 'Billing period',
              hintText: 'YYYY-MM',
              prefixIcon: Icon(Icons.calendar_month_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final period = value?.trim() ?? '';

              if (period.isEmpty && _type != PaymentType.monthlyRent) {
                return null;
              }

              if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(period)) {
                return 'Use YYYY-MM format.';
              }

              return null;
            },
            onChanged: (_) => setState(_resetRequest),
          ),

          _section('Payment due date'),

          OutlinedButton.icon(
            onPressed: _editable ? _pickDueDate : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: _gold,
              padding: const EdgeInsets.all(18),
              side: const BorderSide(color: _border),
            ),
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              _dueDate == null
                  ? 'Choose due date'
                  : DateFormat('MMMM d, yyyy').format(_dueDate!),
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Payment is due by 11:59 PM Philippine time.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),

          const SizedBox(height: 24),

          _notice(
            'Only create charges agreed upon with '
            'your tenant. VRent does not automatically '
            'collect money or debit renter accounts.',
          ),

          if (_error != null) ...[
            const SizedBox(height: 16),
            _notice(_error!, color: _danger),
          ],

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  _saving ||
                      !_validSession ||
                      _selectedTenant == null ||
                      _dueDate == null
                  ? null
                  : _createBill,
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _background,
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.receipt_outlined),
              label: Text(
                _saving
                    ? 'Creating bill...'
                    : _uncertain
                    ? 'Retry same bill'
                    : 'Create rental bill',
              ),
            ),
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
            const Icon(Icons.receipt_long_outlined, color: _gold, size: 54),
            const SizedBox(height: 18),
            Text(
              _available ? 'No eligible tenants' : 'Billing unavailable',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _error ??
                  'Only active tenants of eligible '
                      'Oroquieta City properties can be billed.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.6),
            ),
            const SizedBox(height: 18),
            if (_validSession && PaymentApi.enabled)
              OutlinedButton(
                onPressed: _loadTenants,
                child: const Text('Refresh tenants'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        Widget body;

        if (!_validSession) {
          body = _unavailable();
        } else if (_loading) {
          body = const Center(child: CircularProgressIndicator(color: _gold));
        } else if (!_available || _tenants.isEmpty) {
          body = _unavailable();
        } else {
          body = _form();
        }

        return PopScope(
          canPop: !_saving,
          child: Scaffold(
            backgroundColor: _background,
            appBar: AppBar(
              backgroundColor: _background,
              foregroundColor: _ivory,
              title: const Text('Create rental bill'),
              automaticallyImplyLeading: !_saving,
            ),
            body: SafeArea(child: body),
          ),
        );
      },
    );
  }
}
