import '../widgets/receipt_export_actions.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../models/app_receipt.dart';
import '../models/payment_types.dart';
import '../repositories/payment_repository.dart';
import '../services/payment_api.dart';

class RenterReceiptsScreen extends StatefulWidget {
  final String currentUserId;
  final bool isSuspended;

  const RenterReceiptsScreen({
    super.key,
    required this.currentUserId,
    this.isSuspended = false,
  });

  @override
  State<RenterReceiptsScreen> createState() => _RenterReceiptsScreenState();
}

class _RenterReceiptsScreenState extends State<RenterReceiptsScreen> {
  static const _background = Color(0xFF081F19);
  static const _surface = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _border = Color(0xFF29483C);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _success = Color(0xFF55C995);

  final _repository = PaymentRepository();
  final _api = PaymentApi();
  final _searchController = TextEditingController();

  StreamSubscription<User?>? _authSubscription;
  Stream<List<AppReceipt>>? _receipts;

  PaymentMethod? _method;
  String? _period;
  String _search = '';

  int _limit = 50;
  int _generation = 0;

  bool _loading = true;
  bool _available = false;
  bool _opening = false;

  String? _error;

  bool get _validSession =>
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  @override
  void initState() {
    super.initState();

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      if (user?.uid != widget.currentUserId) {
        _generation++;

        setState(() {
          _receipts = null;
          _available = false;
          _loading = false;
          _error = 'Your session has changed.';
        });
      }
    });

    _connect();
  }

  @override
  void didUpdateWidget(covariant RenterReceiptsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isSuspended != widget.isSuspended) {
      _connect();
    }
  }

  @override
  void dispose() {
    _generation++;
    _authSubscription?.cancel();
    _searchController.dispose();
    _api.dispose();

    super.dispose();
  }

  Future<void> _connect() async {
    final generation = ++_generation;

    setState(() {
      _loading = true;
      _available = false;
      _receipts = null;
      _error = null;
    });

    if (!_validSession || !PaymentApi.enabled) {
      setState(() {
        _loading = false;
      });

      return;
    }

    try {
      final config = await _api.getConfig();

      if (!mounted || generation != _generation || !_validSession) {
        return;
      }

      if (config['enabled'] != true ||
          config['digitalReceiptsEnabled'] != true ||
          config['currency'] != 'PHP' ||
          config['supportedCity'] != 'Oroquieta City') {
        throw StateError('Receipts unavailable.');
      }

      setState(() {
        _available = true;
        _loading = false;

        _receipts = _repository.watchRenterReceipts(limit: _limit);
      });
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      setState(() {
        _loading = false;
        _error = 'Unable to connect to receipt services.';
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
    if (value == null) return 'Not available';

    final time = value.toUtc().add(const Duration(hours: 8));

    return DateFormat('MMM d, yyyy').format(time);
  }

  void _loadMore() {
    if (_limit >= 200 || !_validSession || !_available) {
      return;
    }

    setState(() {
      _limit = (_limit + 50).clamp(50, 200).toInt();

      _receipts = _repository.watchRenterReceipts(limit: _limit);
    });
  }

  Future<void> _openReceipt(String receiptId) async {
    if (_opening || !_validSession || !_available) {
      return;
    }

    setState(() {
      _opening = true;
    });

    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VerifiedReceiptScreen(
            receiptId: receiptId,
            currentUserId: widget.currentUserId,
            isSuspended: widget.isSuspended,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  Widget _summary(List<AppReceipt> receipts) {
    final total = receipts.fold<int>(
      0,
      (sum, receipt) => sum + receipt.amountCentavos,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_surface, _elevated]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.receipt_long_outlined, color: _gold, size: 30),
          const SizedBox(height: 18),
          const Text(
            'RECORDED PAYMENTS',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _money(total),
              style: const TextStyle(
                color: _ivory,
                fontSize: 36,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${receipts.length} loaded receipt records',
            style: const TextStyle(color: _muted),
          ),
          const SizedBox(height: 6),
          const Text(
            'Totals cover loaded records only.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _filters(List<AppReceipt> receipts) {
    final periods =
        receipts
            .map((receipt) => receipt.billingPeriod)
            .where((period) => period.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a));

    final selectedPeriod = periods.contains(_period) ? _period : null;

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
            hintText: 'Search receipts',
            prefixIcon: const Icon(Icons.search, color: _gold),
            suffixIcon: _search.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _searchController.clear();

                      setState(() {
                        _search = '';
                      });
                    },
                    icon: const Icon(Icons.close),
                  ),
            filled: true,
            fillColor: _surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<String>(
          key: ValueKey(selectedPeriod),
          initialValue: selectedPeriod,
          isExpanded: true,
          dropdownColor: _surface,
          style: const TextStyle(color: _ivory),
          decoration: const InputDecoration(
            labelText: 'Billing period',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('All billing periods'),
            ),
            ...periods.map(
              (period) =>
                  DropdownMenuItem<String>(value: period, child: Text(period)),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _period = value;
            });
          },
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<PaymentMethod>(
          initialValue: _method,
          isExpanded: true,
          dropdownColor: _surface,
          style: const TextStyle(color: _ivory),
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
      ],
    );
  }

  Widget _receiptCard(AppReceipt receipt) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_outlined, color: _gold, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  receipt.paymentType.label,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.check_circle_outline, color: _success, size: 20),
            ],
          ),

          const SizedBox(height: 16),

          Text(
            _money(receipt.amountCentavos),
            style: const TextStyle(
              color: _ivory,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          Text(receipt.propertyTitle, style: const TextStyle(color: _muted)),

          const SizedBox(height: 6),

          Text(
            '${receipt.paymentMethod.label} '
            '| ${_date(receipt.issuedAt)}',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),

          if (receipt.billingPeriod.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Billing period: ${receipt.billingPeriod}',
              style: const TextStyle(color: _gold, fontSize: 12),
            ),
          ],

          const SizedBox(height: 12),

          Text(
            receipt.receiptNumber,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _opening || !_validSession
                  ? null
                  : () => _openReceipt(receipt.id),
              style: OutlinedButton.styleFrom(
                foregroundColor: _gold,
                side: const BorderSide(color: _gold),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('View digital receipt'),
            ),
          ),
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
            const Icon(Icons.receipt_long_outlined, color: _gold, size: 52),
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

  Widget _content(List<AppReceipt> receipts) {
    final owned = receipts
        .where(
          (receipt) =>
              receipt.isValid && receipt.renterId == widget.currentUserId,
        )
        .toList();

    final periodExists = owned.any(
      (receipt) => receipt.billingPeriod == _period,
    );

    final filtered = owned.where((receipt) {
      if (_method != null && receipt.paymentMethod != _method) {
        return false;
      }

      if (_period != null && periodExists && receipt.billingPeriod != _period) {
        return false;
      }

      final searchable = [
        receipt.receiptNumber,
        receipt.propertyTitle,
        receipt.ownerName,
        receipt.billingPeriod,
        receipt.paymentType.label,
        receipt.paymentMethod.label,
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
            'YOUR PAYMENT RECORDS',
            style: TextStyle(
              color: _gold,
              letterSpacing: 2,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Receipts.',
            style: TextStyle(
              color: _ivory,
              fontFamily: 'Playfair Display',
              fontSize: 36,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Keep your rental payment acknowledgments '
            'organized in one place.',
            style: TextStyle(color: _muted, height: 1.5),
          ),

          const SizedBox(height: 24),

          _summary(owned),

          const SizedBox(height: 24),

          _filters(owned),

          const SizedBox(height: 24),

          Text(
            '${filtered.length} matching receipts',
            style: const TextStyle(color: _ivory, fontWeight: FontWeight.w700),
          ),

          const SizedBox(height: 14),

          if (filtered.isEmpty)
            _message(
              'No matching receipts',
              'Receipts appear after your owner '
                  'verifies a payment.',
            )
          else
            ...filtered.map(_receiptCard),

          if (receipts.length >= _limit && _limit < 200)
            OutlinedButton(
              onPressed: _loadMore,
              child: const Text('Load more receipts'),
            ),

          if (receipts.length >= 200)
            const Text(
              'Showing the latest 200 records.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted),
            ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _body() {
    if (!_validSession) {
      return _message(
        'Access unavailable',
        'Your account cannot access receipts.',
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _gold));
    }

    if (_error != null) {
      return _message('Unable to load receipts', _error!, retry: true);
    }

    if (!_available || _receipts == null) {
      return _message(
        'Receipts coming soon',
        'Digital receipts will become available '
            'when payment services are enabled.',
      );
    }

    return StreamBuilder<List<AppReceipt>>(
      key: ValueKey('${widget.currentUserId}:$_limit:$_generation'),
      stream: _receipts,
      builder: (context, snapshot) {
        if (!_validSession) {
          return const SizedBox.shrink();
        }

        if (snapshot.hasError) {
          return _message(
            'Unable to load receipts',
            'Refresh your records and try again.',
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
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _ivory,
        title: const Text('Digital receipts'),
        actions: [
          IconButton(
            tooltip: 'Refresh receipts',
            onPressed: _loading ? null : _connect,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(child: _body()),
    );
  }
}

class VerifiedReceiptScreen extends StatefulWidget {
  final String receiptId;
  final String currentUserId;
  final bool isSuspended;

  const VerifiedReceiptScreen({
    super.key,
    required this.receiptId,
    required this.currentUserId,
    this.isSuspended = false,
  });

  @override
  State<VerifiedReceiptScreen> createState() => _VerifiedReceiptScreenState();
}

class _VerifiedReceiptScreenState extends State<VerifiedReceiptScreen> {
  static const _background = Color(0xFF081F19);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _ink = Color(0xFF102E25);

  final _api = PaymentApi();

  StreamSubscription<User?>? _authSubscription;

  AppReceipt? _receipt;

  bool _loading = true;
  int _generation = 0;

  bool get _validSession =>
      !widget.isSuspended &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  @override
  void initState() {
    super.initState();

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!mounted) return;

      if (user?.uid != widget.currentUserId) {
        _generation++;

        setState(() {
          _receipt = null;
          _loading = false;
        });
      }
    });

    _loadReceipt();
  }

  @override
  void didUpdateWidget(covariant VerifiedReceiptScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.receiptId != widget.receiptId ||
        oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isSuspended != widget.isSuspended) {
      _loadReceipt();
    }
  }

  @override
  void dispose() {
    _generation++;
    _authSubscription?.cancel();
    _api.dispose();

    super.dispose();
  }

  Future<void> _loadReceipt() async {
    final generation = ++_generation;

    setState(() {
      _loading = true;
      _receipt = null;
    });

    if (!_validSession || !PaymentApi.enabled) {
      setState(() {
        _loading = false;
      });

      return;
    }

    try {
      final receipt = await _api.getVerifiedReceipt(
        receiptId: widget.receiptId,
      );

      if (!mounted || generation != _generation || !_validSession) {
        return;
      }

      if (!receipt.isValid || receipt.renterId != widget.currentUserId) {
        throw StateError('Receipt access denied.');
      }

      setState(() {
        _receipt = receipt;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      setState(() {
        _receipt = null;
        _loading = false;
      });
    }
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
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _document(AppReceipt receipt) {
    final amount = NumberFormat.currency(
      locale: 'en_PH',
      symbol: '\u20B1',
      decimalDigits: 2,
    ).format(receipt.amountCentavos / 100);

    final issuedAt = receipt.issuedAt;

    final date = issuedAt == null
        ? 'Not available'
        : '${DateFormat('MMM d, yyyy - h:mm a').format(issuedAt.toUtc().add(const Duration(hours: 8)))} PHT';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _ivory,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Text(
                'VRent.',
                style: TextStyle(
                  color: _ink,
                  fontFamily: 'Playfair Display',
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'PAYMENT ACKNOWLEDGMENT',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _ink,
                  fontSize: 11,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 24),

              const Icon(
                Icons.check_circle_outline,
                color: Color(0xFF176B45),
                size: 58,
              ),

              const SizedBox(height: 14),

              const Text(
                'Owner-confirmed payment',
                style: TextStyle(
                  color: Color(0xFF176B45),
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 12),

              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amount,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Divider(color: Colors.black26),

              _detail('Receipt number', receipt.receiptNumber),

              _detail('Issued on', date),
              _detail('Property', receipt.propertyTitle),
              _detail('Address', receipt.propertyAddress),
              _detail('City', receipt.city),
              _detail('Received from', receipt.renterName),
              _detail('Received by', receipt.ownerName),

              _detail('Payment type', receipt.paymentType.label),

              _detail('Payment method', receipt.paymentMethod.label),

              if (receipt.billingPeriod.isNotEmpty)
                _detail('Billing period', receipt.billingPeriod),

              if (receipt.referenceNumber.isNotEmpty)
                _detail('Reference', receipt.referenceNumber),

              _detail('Currency', 'PHP'),

              const Divider(color: Colors.black26),

              _detail('Amount received', amount),

              const SizedBox(height: 20),

              const Text(
                'Record consistency checked against '
                'the associated verified VRent payment.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF176B45),
                  fontSize: 11,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 14),

              const Text(
                'This document acknowledges a manually '
                'recorded payment. It is not a bank '
                'confirmation or a BIR tax invoice.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 10,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        OutlinedButton.icon(
          onPressed: _loadReceipt,
          icon: const Icon(Icons.refresh),
          label: const Text('Revalidate receipt'),
          style: OutlinedButton.styleFrom(foregroundColor: _gold),
        ),

        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;

    if (_loading && _validSession) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else if (!_validSession || _receipt == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, color: _gold, size: 52),
              const SizedBox(height: 18),
              const Text(
                'Receipt unavailable',
                style: TextStyle(
                  color: _ivory,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'The receipt could not be retrieved '
                'or its integrity could not be validated.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, height: 1.6),
              ),
              if (_validSession && PaymentApi.enabled) ...[
                const SizedBox(height: 18),
                OutlinedButton(
                  onPressed: _loadReceipt,
                  child: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      );
    } else {
      body = _document(_receipt!);
    }

    return Scaffold(
      backgroundColor: _background,
      bottomNavigationBar: _receipt == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Export receipt PDF'),
                  onPressed: () {
                    final receipt = _receipt;

                    if (receipt == null ||
                        !receipt.isValid ||
                        receipt.renterId != widget.currentUserId ||
                        widget.isSuspended ||
                        FirebaseAuth.instance.currentUser?.uid !=
                            widget.currentUserId) {
                      return;
                    }

                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => SafeArea(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: ReceiptExportActions(
                            key: ValueKey(receipt.id),
                            receiptId: receipt.id,
                            currentUserId: widget.currentUserId,
                            role: 'renter',
                            isSuspended: widget.isSuspended,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _ivory,
        title: const Text('Payment acknowledgment'),
      ),
      body: SafeArea(child: body),
    );
  }
}
