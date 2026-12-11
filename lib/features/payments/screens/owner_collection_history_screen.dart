import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/app_payment.dart';
import '../models/payment_types.dart';
import '../services/payment_api.dart';

class OwnerCollectionHistoryScreen extends StatefulWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;

  final Future<void> Function(String receiptId)? onOpenReceipt;

  const OwnerCollectionHistoryScreen({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
    this.onOpenReceipt,
  });

  @override
  State<OwnerCollectionHistoryScreen> createState() =>
      _OwnerCollectionHistoryScreenState();
}

class _OwnerCollectionHistoryScreenState
    extends State<OwnerCollectionHistoryScreen> {
  static const _background = Color(0xFF081F19);
  static const _surface = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _border = Color(0xFF29483C);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _success = Color(0xFF55C995);

  final _api = PaymentApi();
  final _db = FirebaseFirestore.instance;
  final _searchController = TextEditingController();

  StreamSubscription<User?>? _authSubscription;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _profileSubscription;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _collectionSubscription;

  List<AppPayment> _payments = [];

  String? _propertyId;
  String? _month;
  PaymentMethod? _method;

  String _search = '';
  String? _error;

  int _limit = 50;
  int _generation = 0;

  bool _loading = true;
  bool _available = false;
  bool _serverData = false;
  bool _opening = false;

  bool get _validSession =>
      widget.isVerified &&
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _canAccess => _validSession && _available && _serverData;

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
  void didUpdateWidget(covariant OwnerCollectionHistoryScreen oldWidget) {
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
    _collectionSubscription?.cancel();

    _searchController.dispose();
    _api.dispose();

    super.dispose();
  }

  bool _validProfile(Map<String, dynamic>? data) {
    return data != null &&
        data['role'] == 'owner' &&
        data['isVerified'] == true &&
        data['isSuspended'] == false;
  }

  void _disconnect(String message) {
    _generation++;

    _profileSubscription?.cancel();
    _collectionSubscription?.cancel();

    if (!mounted) return;

    setState(() {
      _payments = [];
      _loading = false;
      _available = false;
      _serverData = false;
      _error = message;
    });
  }

  Future<void> _connect() async {
    final generation = ++_generation;

    _profileSubscription?.cancel();
    _collectionSubscription?.cancel();

    setState(() {
      _payments = [];
      _loading = true;
      _available = false;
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

      if (!_validProfile(profile.data())) {
        throw StateError('Owner access unavailable.');
      }

      final config = await _api.getConfig();

      if (!mounted || generation != _generation || !_validSession) {
        return;
      }

      if (config['enabled'] != true ||
          config['currency'] != 'PHP' ||
          config['city'] != 'Oroquieta City') {
        throw StateError('Collection services unavailable.');
      }

      setState(() {
        _available = true;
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

      _watchCollections(generation);
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      _disconnect('Unable to connect to collection history.');
    }
  }

  void _watchCollections(int generation) {
    _collectionSubscription?.cancel();

    _collectionSubscription = _db
        .collection('payments')
        .where('ownerId', isEqualTo: widget.currentUserId)
        .where('status', isEqualTo: 'verified')
        .orderBy('verifiedAt', descending: true)
        .limit(_limit)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) {
            if (!mounted ||
                generation != _generation ||
                !_validSession ||
                !_available) {
              return;
            }

            if (snapshot.metadata.isFromCache ||
                snapshot.metadata.hasPendingWrites) {
              setState(() {
                _payments = [];
                _serverData = false;
                _loading = false;
                _error = 'Live collection data unavailable.';
              });

              return;
            }

            try {
              final payments = snapshot.docs
                  .map((doc) => AppPayment.fromMap(doc.id, doc.data()))
                  .toList();

              if (payments.any(
                (payment) =>
                    !payment.isValid ||
                    payment.ownerId != widget.currentUserId ||
                    payment.status != PaymentStatus.verified ||
                    payment.verifiedAt == null ||
                    !payment.hasReceipt ||
                    payment.currency != 'PHP',
              )) {
                throw StateError('Invalid collection records.');
              }

              setState(() {
                _payments = payments;
                _serverData = true;
                _loading = false;
                _error = null;
              });
            } catch (_) {
              setState(() {
                _payments = [];
                _serverData = false;
                _loading = false;
                _error = 'Collection records could not be validated.';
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
              _error = 'Unable to load collection records.';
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

  DateTime _philippineTime(DateTime value) {
    return value.toUtc().add(const Duration(hours: 8));
  }

  String _monthKey(DateTime value) {
    return DateFormat('yyyy-MM').format(_philippineTime(value));
  }

  String _date(DateTime? value) {
    if (value == null) return 'Not available';

    return DateFormat('MMM d, yyyy').format(_philippineTime(value));
  }

  int _total(List<AppPayment> payments) {
    return payments.fold<int>(
      0,
      (runningTotal, payment) => runningTotal + payment.amountCentavos,
    );
  }

  void _loadMore() {
    if (!_canAccess || _limit >= 200) return;

    setState(() {
      _limit = (_limit + 50).clamp(50, 200).toInt();
    });

    _connect();
  }

  Future<void> _openReceipt(String receiptId) async {
    if (!_canAccess || _opening || widget.onOpenReceipt == null) {
      return;
    }

    setState(() {
      _opening = true;
    });

    try {
      await widget.onOpenReceipt!(receiptId);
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

  Widget _summary(List<AppPayment> filtered) {
    final currentMonth = _monthKey(DateTime.now());

    final monthlyPayments = _payments
        .where((payment) => _monthKey(payment.verifiedAt!) == currentMonth)
        .toList();

    return _panel([
      const Text(
        'VERIFIED COLLECTIONS',
        style: TextStyle(
          color: _gold,
          letterSpacing: 2,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),

      const SizedBox(height: 14),

      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          _money(_total(_payments)),
          style: const TextStyle(
            color: _success,
            fontSize: 38,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      const SizedBox(height: 10),

      Text(
        '${_payments.length} loaded verified payments',
        style: const TextStyle(color: _muted),
      ),

      const SizedBox(height: 18),

      const Divider(color: _border),

      const SizedBox(height: 12),

      _detail('Verified this month', _money(_total(monthlyPayments))),

      _detail('Matching filtered records', '${filtered.length}'),

      _detail('Filtered collections', _money(_total(filtered))),

      const SizedBox(height: 10),

      const Text(
        'Totals cover loaded records only. '
        'Collections are grouped by verification date, '
        'not the date funds were actually received.',
        style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
      ),
    ]);
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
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

  Widget _bar({
    required String label,
    required int amount,
    required int maximum,
    Color color = _gold,
  }) {
    final fraction = maximum == 0
        ? 0.0
        : (amount / maximum).clamp(0.0, 1.0).toDouble();

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ),
              Text(
                _money(amount),
                style: const TextStyle(
                  color: _ivory,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 9,
              backgroundColor: _elevated,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthlyTrend() {
    final now = _philippineTime(DateTime.now());

    final months = <String, int>{};

    for (var offset = 5; offset >= 0; offset--) {
      final month = DateTime.utc(now.year, now.month - offset, 1);

      months[DateFormat('yyyy-MM').format(month)] = 0;
    }

    for (final payment in _payments) {
      final key = _monthKey(payment.verifiedAt!);

      if (months.containsKey(key)) {
        months[key] = months[key]! + payment.amountCentavos;
      }
    }

    final maximum = months.values.fold<int>(
      0,
      (highest, value) => value > highest ? value : highest,
    );

    return _panel([
      const Text(
        'Last six months',
        style: TextStyle(color: _ivory, fontWeight: FontWeight.w700),
      ),

      const SizedBox(height: 18),

      ...months.entries.map(
        (entry) =>
            _bar(label: entry.key, amount: entry.value, maximum: maximum),
      ),

      const Text(
        'Loaded records only. A zero bar does not '
        'establish that no payments occurred.',
        style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
      ),
    ]);
  }

  Widget _methodBreakdown(List<AppPayment> payments) {
    final methods = <PaymentMethod, int>{};

    for (final payment in payments) {
      methods.update(
        payment.method,
        (value) => value + payment.amountCentavos,
        ifAbsent: () => payment.amountCentavos,
      );
    }

    final total = _total(payments);

    return _panel([
      if (methods.isEmpty)
        const Text(
          'No matching collection records.',
          style: TextStyle(color: _muted),
        )
      else
        ...methods.entries.map(
          (entry) => _bar(
            label: entry.key.label,
            amount: entry.value,
            maximum: total,
            color: _success,
          ),
        ),
    ]);
  }

  Widget _filters() {
    final properties = <String, String>{};

    final months = <String>{};

    for (final payment in _payments) {
      properties[payment.propertyId] = payment.propertyTitle;

      months.add(_monthKey(payment.verifiedAt!));
    }

    final monthList = months.toList()..sort((a, b) => b.compareTo(a));

    final selectedProperty = properties.containsKey(_propertyId)
        ? _propertyId
        : null;

    final selectedMonth = months.contains(_month) ? _month : null;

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
            hintText: 'Search collections',
            prefixIcon: const Icon(Icons.search, color: _gold),
            filled: true,
            fillColor: _surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<String>(
          key: ValueKey('property:$selectedProperty'),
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

        const SizedBox(height: 12),

        DropdownButtonFormField<String>(
          key: ValueKey('month:$selectedMonth'),
          initialValue: selectedMonth,
          isExpanded: true,
          dropdownColor: _surface,
          decoration: const InputDecoration(
            labelText: 'Verification month',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('All months'),
            ),

            ...monthList.map(
              (month) =>
                  DropdownMenuItem<String>(value: month, child: Text(month)),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _month = value;
            });
          },
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<PaymentMethod>(
          initialValue: _method,
          isExpanded: true,
          dropdownColor: _surface,
          decoration: const InputDecoration(
            labelText: 'Payment method',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<PaymentMethod>(
              value: null,
              child: Text('All payment methods'),
            ),

            ...PaymentMethod.values
                .where((method) => method != PaymentMethod.unknown)
                .map(
                  (method) => DropdownMenuItem<PaymentMethod>(
                    value: method,
                    child: Text(method.label),
                  ),
                ),
          ],
          onChanged: (value) {
            setState(() {
              _method = value;
            });
          },
        ),

        const SizedBox(height: 12),

        TextButton.icon(
          onPressed: () {
            _searchController.clear();

            setState(() {
              _search = '';
              _propertyId = null;
              _month = null;
              _method = null;
            });
          },
          icon: const Icon(Icons.filter_alt_off),
          label: const Text('Clear filters'),
        ),
      ],
    );
  }

  Widget _collectionCard(AppPayment payment) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _panel([
        Row(
          children: [
            const Icon(Icons.check_circle_outline, color: _success, size: 26),

            const SizedBox(width: 12),

            Expanded(
              child: Text(
                payment.renterName,
                style: const TextStyle(
                  color: _ivory,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Text(
          _money(payment.amountCentavos),
          style: const TextStyle(
            color: _success,
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 12),

        _detail('Property', payment.propertyTitle),
        _detail('Payment type', payment.type.label),
        _detail('Method', payment.method.label),
        _detail('Verified on', _date(payment.verifiedAt)),

        if (payment.billingPeriod.isNotEmpty)
          _detail('Billing period', payment.billingPeriod),

        if (payment.referenceNumber.isNotEmpty)
          _detail('Reference', payment.referenceNumber),

        const SizedBox(height: 14),

        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: !_canAccess || _opening || widget.onOpenReceipt == null
                ? null
                : () => _openReceipt(payment.receiptId),
            style: OutlinedButton.styleFrom(
              foregroundColor: _gold,
              side: const BorderSide(color: _gold),
            ),
            icon: const Icon(Icons.receipt_outlined),
            label: const Text('View receipt'),
          ),
        ),
      ]),
    );
  }

  List<AppPayment> _filteredPayments() {
    final propertyExists = _payments.any(
      (payment) => payment.propertyId == _propertyId,
    );

    final monthExists = _payments.any(
      (payment) => _monthKey(payment.verifiedAt!) == _month,
    );

    return _payments.where((payment) {
      if (_propertyId != null &&
          propertyExists &&
          payment.propertyId != _propertyId) {
        return false;
      }

      if (_month != null &&
          monthExists &&
          _monthKey(payment.verifiedAt!) != _month) {
        return false;
      }

      if (_method != null && payment.method != _method) {
        return false;
      }

      final searchable = [
        payment.renterName,
        payment.propertyTitle,
        payment.type.label,
        payment.method.label,
        payment.billingPeriod,
        payment.referenceNumber,
        payment.id,
      ].join(' ').toLowerCase();

      return searchable.contains(_search);
    }).toList();
  }

  Widget _content() {
    final filtered = _filteredPayments();

    return RefreshIndicator(
      color: _gold,
      onRefresh: _connect,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'PROPERTY FINANCIAL RECORDS',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Collection history.',
            style: TextStyle(
              color: _ivory,
              fontFamily: 'Playfair Display',
              fontSize: 34,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Review verified rental payments and '
            'monitor your property collections.',
            style: TextStyle(color: _muted, height: 1.5),
          ),

          const SizedBox(height: 24),

          _summary(filtered),

          _section('Monthly collections'),

          _monthlyTrend(),

          _section('Filter collections'),

          _filters(),

          _section('Payment method breakdown'),

          _methodBreakdown(filtered),

          _section('Verified payment records'),

          Text(
            '${filtered.length} matching payments',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),

          const SizedBox(height: 14),

          if (filtered.isEmpty)
            _panel([
              const Text(
                'No matching collections.',
                style: TextStyle(color: _muted),
              ),
            ])
          else
            ...filtered.map(_collectionCard),

          if (_payments.length >= _limit && _limit < 200)
            OutlinedButton(
              onPressed: _loadMore,
              child: const Text('Load more collections'),
            ),

          if (_payments.length >= 200)
            const Text(
              'Showing the latest 200 verified records.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted),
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
            const Icon(Icons.bar_chart, color: _gold, size: 54),

            const SizedBox(height: 18),

            const Text(
              'Collections unavailable',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              _error ??
                  'Collection history requires an '
                      'active, verified owner account '
                      'and enabled payment services.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.6),
            ),

            if (_validSession && PaymentApi.enabled) ...[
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

  @override
  Widget build(BuildContext context) {
    Widget body;

    if (!_validSession) {
      body = _unavailable();
    } else if (_loading) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else if (!_canAccess) {
      body = _unavailable();
    } else {
      body = _content();
    }

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _ivory,
        title: const Text('Collection history'),
        actions: [
          IconButton(
            tooltip: 'Refresh collections',
            onPressed: _loading || _opening ? null : _connect,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}
