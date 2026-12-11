import 'owner_collection_history_screen.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/app_payment.dart';
import '../models/payment_types.dart';
import '../services/payment_api.dart';

class OwnerPaymentsScreen extends StatefulWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;

  final Future<void> Function()? onCreateBill;

  final Future<void> Function(String paymentId)? onReviewPayment;

  final Future<void> Function(String receiptId)? onOpenReceipt;

  const OwnerPaymentsScreen({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
    this.onCreateBill,
    this.onReviewPayment,
    this.onOpenReceipt,
  });

  @override
  State<OwnerPaymentsScreen> createState() => _OwnerPaymentsScreenState();
}

class _OwnerPaymentsScreenState extends State<OwnerPaymentsScreen> {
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
  static const _blue = Color(0xFF80B7E8);

  final _api = PaymentApi();

  final _searchController = TextEditingController();

  final _db = FirebaseFirestore.instance;

  StreamSubscription<User?>? _authSubscription;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _profileSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _paymentSubscription;

  List<AppPayment> _payments = [];

  PaymentStatus? _filter;

  String _search = '';

  String? _propertyId;
  String? _error;

  int _limit = 50;
  int _generation = 0;

  bool _loading = true;
  bool _available = false;
  bool _profileActive = false;
  bool _serverData = false;
  bool _opening = false;

  bool get _validSession =>
      widget.isVerified &&
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _canAccess =>
      _validSession && _profileActive && _available && _serverData;

  @override
  void initState() {
    super.initState();

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      if (user?.uid != widget.currentUserId) {
        _disconnect('Your session has changed.');
      }
    });

    _connect();
  }

  @override
  void didUpdateWidget(covariant OwnerPaymentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isVerified != widget.isVerified ||
        oldWidget.isSuspended != widget.isSuspended) {
      _connect();
    }
  }

  @override
  void dispose() {
    _generation++;

    _authSubscription?.cancel();
    _profileSubscription?.cancel();
    _paymentSubscription?.cancel();

    _searchController.dispose();
    _api.dispose();

    super.dispose();
  }

  void _disconnect(String message) {
    _generation++;

    _profileSubscription?.cancel();
    _paymentSubscription?.cancel();

    if (!mounted) return;

    setState(() {
      _payments = [];
      _available = false;
      _profileActive = false;
      _serverData = false;
      _loading = false;
      _error = message;
    });
  }

  bool _validProfile(Map<String, dynamic>? data) {
    return data != null &&
        data['role'] == 'owner' &&
        data['isVerified'] == true &&
        data['isSuspended'] == false;
  }

  Future<void> _connect() async {
    final generation = ++_generation;

    _profileSubscription?.cancel();
    _paymentSubscription?.cancel();

    setState(() {
      _payments = [];
      _loading = true;
      _available = false;
      _profileActive = false;
      _serverData = false;
      _error = null;
    });

    if (!_validSession || !PaymentApi.enabled) {
      setState(() {
        _loading = false;
      });

      return;
    }

    try {
      final profileReference = _db
          .collection('users')
          .doc(widget.currentUserId);

      final profile = await profileReference.get(
        const GetOptions(source: Source.server),
      );

      if (!mounted || generation != _generation || !_validSession) {
        return;
      }

      if (!_validProfile(profile.data())) {
        throw StateError('Owner access unavailable.');
      }

      final config = await _api.getConfig();

      if (!mounted || generation != _generation || !_validSession) {
        return;
      }

      if (config['enabled'] != true ||
          config['manualPaymentsEnabled'] != true ||
          config['currency'] != 'PHP' ||
          config['supportedCity'] != 'Oroquieta City') {
        throw StateError('Payments unavailable.');
      }

      setState(() {
        _available = true;
        _profileActive = true;
      });

      _profileSubscription = profileReference
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              if (!mounted || generation != _generation) {
                return;
              }

              if (snapshot.metadata.isFromCache ||
                  snapshot.metadata.hasPendingWrites ||
                  !_validProfile(snapshot.data())) {
                _disconnect('Your owner access could not be confirmed.');
              }
            },
            onError: (Object error) {
              if (generation == _generation) {
                _disconnect('Unable to confirm owner access.');
              }
            },
          );

      _watchPayments(generation);
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      _disconnect('Unable to connect to owner payment services.');
    }
  }

  void _watchPayments(int generation) {
    _paymentSubscription?.cancel();

    _paymentSubscription = _db
        .collection('payments')
        .where('ownerId', isEqualTo: widget.currentUserId)
        .orderBy('createdAt', descending: true)
        .limit(_limit)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) {
            if (!mounted ||
                generation != _generation ||
                !_validSession ||
                !_profileActive) {
              return;
            }

            if (snapshot.metadata.isFromCache ||
                snapshot.metadata.hasPendingWrites) {
              setState(() {
                _payments = [];
                _serverData = false;
                _loading = false;
                _error = 'Live payment records are unavailable.';
              });

              return;
            }

            try {
              final records = snapshot.docs
                  .map((doc) => AppPayment.fromMap(doc.id, doc.data()))
                  .toList();

              if (records.any(
                (payment) =>
                    !payment.isValid ||
                    payment.ownerId != widget.currentUserId ||
                    payment.currency != 'PHP',
              )) {
                throw StateError('Invalid payment records.');
              }

              setState(() {
                _payments = records;
                _serverData = true;
                _loading = false;
                _error = null;
              });
            } catch (_) {
              setState(() {
                _payments = [];
                _serverData = false;
                _loading = false;
                _error = 'Payment records could not be validated.';
              });
            }
          },
          onError: (Object error) {
            if (!mounted || generation != _generation) {
              return;
            }

            setState(() {
              _payments = [];
              _serverData = false;
              _loading = false;
              _error = 'Unable to load payment records.';
            });
          },
        );
  }

  String _money(int centavos) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '\u20B1',
      decimalDigits: 2,
    ).format(centavos / 100);
  }

  String _date(DateTime? value) {
    if (value == null) return 'Not available';

    return DateFormat('MMM d, yyyy')
        .format(value.toUtc().add(const Duration(hours: 8)));
  }

  bool _actionable(AppPayment payment) {
    return payment.status == PaymentStatus.pending ||
        payment.status == PaymentStatus.rejected;
  }

  bool _overdue(AppPayment payment) {
    return _actionable(payment) &&
        payment.dueAt != null &&
        payment.dueAt!.isBefore(DateTime.now());
  }

  Color _statusColor(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.pending:
        return _warning;

      case PaymentStatus.submitted:
        return _blue;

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
    if (!_canAccess || _limit >= 200) return;

    setState(() {
      _limit = (_limit + 50).clamp(50, 200).toInt();
      _loading = true;
      _serverData = false;
    });

    _watchPayments(_generation);
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (!_canAccess || _opening) return;

    setState(() {
      _opening = true;
    });

    try {
      await action();

      if (mounted && _validSession) {
        await _connect();
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to complete this action.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  Widget _summaryCard({
    required String title,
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
          Icon(icon, color: color, size: 25),

          const SizedBox(height: 16),

          Text(title, style: const TextStyle(color: _muted, fontSize: 12)),

          const SizedBox(height: 8),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary() {
    final outstanding = _payments
        .where((payment) => payment.isOutstanding)
        .fold<int>(
          0,
          (runningTotal, payment) => runningTotal + payment.amountCentavos,
        );

    final collected = _payments
        .where((payment) => payment.status == PaymentStatus.verified)
        .fold<int>(
          0,
          (runningTotal, payment) => runningTotal + payment.amountCentavos,
        );

    final overdue = _payments
        .where(_overdue)
        .fold<int>(
          0,
          (runningTotal, payment) => runningTotal + payment.amountCentavos,
        );

    final submitted = _payments
        .where((payment) => payment.status == PaymentStatus.submitted)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                title: 'Outstanding',
                value: _money(outstanding),
                icon: Icons.account_balance_wallet_outlined,
                color: _gold,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                title: 'Verified collections',
                value: _money(collected),
                icon: Icons.trending_up,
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
                title: 'Overdue bills',
                value: _money(overdue),
                icon: Icons.schedule,
                color: _danger,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                title: 'Awaiting review',
                value: '$submitted',
                icon: Icons.fact_check_outlined,
                color: _blue,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        Text(
          'Summary of ${_payments.length} loaded records. '
          'Not a complete accounting statement.',
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _quickActions() {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: widget.onCreateBill == null || _opening || !_canAccess
                ? null
                : () => _runAction(widget.onCreateBill!),
            style: FilledButton.styleFrom(
              backgroundColor: _gold,
              foregroundColor: _background,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Create bill'),
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _filter = PaymentStatus.submitted;
              });
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: _gold,
              side: const BorderSide(color: _gold),
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Review queue'),
          ),
        ),
      ],
    );
  }

  Widget _filters() {
    final properties = <String, String>{};

    for (final payment in _payments) {
      properties[payment.propertyId] = payment.propertyTitle;
    }

    final selectedProperty = properties.containsKey(_propertyId)
        ? _propertyId
        : null;

    final statuses = <PaymentStatus?>[
      null,
      PaymentStatus.pending,
      PaymentStatus.submitted,
      PaymentStatus.verified,
      PaymentStatus.rejected,
      PaymentStatus.cancelled,
    ];

    return Column(
      children: [
        TextField(
          controller: _searchController,
          style: const TextStyle(color: _ivory),
          onChanged: (value) {
            setState(() {
              _search = value.trim().toLowerCase();
            });
          },
          decoration: InputDecoration(
            hintText: 'Search renters or bills',
            prefixIcon: const Icon(Icons.search, color: _gold),
            filled: true,
            fillColor: _surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<String>(
          key: ValueKey(selectedProperty),
          initialValue: selectedProperty,
          isExpanded: true,
          dropdownColor: _surface,
          decoration: const InputDecoration(
            labelText: 'Property',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('All properties'),
            ),
            ...properties.entries.map(
              (entry) => DropdownMenuItem<String>(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _propertyId = value;
            });
          },
        ),

        const SizedBox(height: 14),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: statuses.map((status) {
              final selected = status == _filter;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(status?.label ?? 'All'),
                  selected: selected,
                  selectedColor: _gold,
                  backgroundColor: _surface,
                  checkmarkColor: _background,
                  labelStyle: TextStyle(color: selected ? _background : _muted),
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
        ),
      ],
    );
  }

  Widget _detail(String label, String value, {Color color = _ivory}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(color: color, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentCard(AppPayment payment) {
    final color = _statusColor(payment.status);

    final overdue = _overdue(payment);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: overdue ? _danger : _border),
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
                child: const Icon(Icons.person_outline, color: _gold),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.renterName,
                      style: const TextStyle(
                        color: _ivory,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      payment.propertyTitle,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  payment.status.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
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

          const SizedBox(height: 14),

          _detail('Payment type', payment.type.label),

          if (payment.billingPeriod.isNotEmpty)
            _detail('Billing period', payment.billingPeriod),

          _detail(
            'Due date',
            _date(payment.dueAt),
            color: overdue ? _danger : _ivory,
          ),

          if (payment.method != PaymentMethod.unknown)
            _detail('Payment method', payment.method.label),

          if (payment.submittedAt != null)
            _detail('Submitted', _date(payment.submittedAt)),

          if (payment.verifiedAt != null)
            _detail('Verified', _date(payment.verifiedAt), color: _success),

          if (overdue)
            const Text(
              'Payment is past its due date.',
              style: TextStyle(color: _danger, fontSize: 12),
            ),

          if (payment.status == PaymentStatus.rejected)
            _detail(
              'Rejection reason',
              payment.rejectionReason,
              color: _danger,
            ),

          if (payment.status == PaymentStatus.submitted) ...[
            const SizedBox(height: 12),

            const Text(
              'Confirm actual receipt of funds before '
              'verifying this payment.',
              style: TextStyle(color: _warning, fontSize: 12, height: 1.5),
            ),

            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed:
                    widget.onReviewPayment == null || _opening || !_canAccess
                    ? null
                    : () =>
                          _runAction(() => widget.onReviewPayment!(payment.id)),
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _background,
                ),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Review payment'),
              ),
            ),
          ],

          if (payment.hasReceipt) ...[
            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed:
                    widget.onOpenReceipt == null || _opening || !_canAccess
                    ? null
                    : () => _runAction(
                        () => widget.onOpenReceipt!(payment.receiptId),
                      ),
                icon: const Icon(Icons.receipt_outlined),
                label: const Text('View receipt'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _message(String title, String description, {bool retry = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.account_balance_wallet_outlined,
              color: _gold,
              size: 54,
            ),

            const SizedBox(height: 18),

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
              const SizedBox(height: 18),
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

  Widget _content() {
    final propertyExists = _payments.any(
      (payment) => payment.propertyId == _propertyId,
    );

    final filtered = _payments.where((payment) {
      if (_filter != null && payment.status != _filter) {
        return false;
      }

      if (_propertyId != null &&
          propertyExists &&
          payment.propertyId != _propertyId) {
        return false;
      }

      final searchable = [
        payment.renterName,
        payment.propertyTitle,
        payment.billingPeriod,
        payment.type.label,
        payment.id,
      ].join(' ').toLowerCase();

      return searchable.contains(_search);
    }).toList();

    return RefreshIndicator(
      color: _gold,
      onRefresh: _connect,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'YOUR PROPERTY FINANCES',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Collections.',
            style: TextStyle(
              color: _ivory,
              fontFamily: 'Playfair Display',
              fontSize: 36,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Manage rental bills, review payments, '
            'and monitor your property collections.',
            style: TextStyle(color: _muted, height: 1.5),
          ),

          const SizedBox(height: 24),

          _summary(),

          const SizedBox(height: 24),

          _quickActions(),

          const SizedBox(height: 20),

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
                    'VRent records manual payments only. '
                    'Submitted payments are not counted '
                    'as verified collections until the '
                    'owner confirms receipt.',
                    style: TextStyle(color: _muted, fontSize: 12, height: 1.6),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          const Text(
            'Renter payments',
            style: TextStyle(
              color: _ivory,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 16),

          _filters(),

          const SizedBox(height: 18),

          Text(
            '${filtered.length} matching records',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),

          const SizedBox(height: 14),

          if (filtered.isEmpty)
            _message(
              'No matching payments',
              'Matching renter bills will appear here.',
            )
          else
            ...filtered.map(_paymentCard),

          if (_payments.length >= _limit && _limit < 200)
            OutlinedButton(
              onPressed: _loadMore,
              child: const Text('Load more payments'),
            ),

          if (_payments.length >= 200)
            const Text(
              'Showing the latest 200 records.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted),
            ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _body() {
    if (!_validSession) {
      return _message(
        'Access unavailable',
        'Only active, verified owners can manage payments.',
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _gold));
    }

    if (_error != null) {
      return _message('Payments unavailable', _error!, retry: true);
    }

    if (!PaymentApi.enabled || !_available) {
      return _message(
        'Collections coming soon',
        'Billing and payment management will be '
            'available when payment services are enabled.',
      );
    }

    if (!_canAccess) {
      return _message(
        'Live records unavailable',
        'Connect to the payment service to view '
            'your financial records.',
        retry: true,
      );
    }

    return _content();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _ivory,
        title: const Text('Payment management'),
        actions: [
          IconButton(
            tooltip: 'Collection history',
            onPressed: !_canAccess || _opening
                ? null
                : () => _runAction(() async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => OwnerCollectionHistoryScreen(
                          currentUserId: widget.currentUserId,
                          isVerified: widget.isVerified,
                          isSuspended: widget.isSuspended,
                          onOpenReceipt: widget.onOpenReceipt,
                        ),
                      ),
                    );
                  }),
            icon: const Icon(Icons.bar_chart),
          ),
          IconButton(
            tooltip: 'Refresh payments',
            onPressed: _loading || _opening ? null : _connect,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(child: _body()),
    );
  }
}
