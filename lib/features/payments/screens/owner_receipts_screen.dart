import '../widgets/receipt_export_actions.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/app_receipt.dart';
import '../services/payment_api.dart';

class OwnerReceiptsScreen extends StatefulWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;
  final String? initialReceiptId;

  const OwnerReceiptsScreen({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
    this.initialReceiptId,
  });

  @override
  State<OwnerReceiptsScreen> createState() => _OwnerReceiptsScreenState();
}

class _OwnerReceiptsScreenState extends State<OwnerReceiptsScreen> {
  static const _background = Color(0xFF081F19);
  static const _surface = Color(0xFF102E25);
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

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _receiptSubscription;

  List<AppReceipt> _receipts = [];

  AppReceipt? _selectedReceipt;

  String _search = '';
  String? _propertyId;
  String? _error;

  int _limit = 50;
  int _generation = 0;

  bool _loading = true;
  bool _available = false;
  bool _serverData = false;
  bool _opening = false;
  bool _initialOpened = false;

  bool get _validSession =>
      widget.isVerified &&
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _canAccess =>
      _validSession && PaymentApi.enabled && _available && _serverData;

  bool _validProfile(Map<String, dynamic>? data) {
    return data != null &&
        data['role'] == 'owner' &&
        data['isVerified'] == true &&
        data['isSuspended'] == false;
  }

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
  void didUpdateWidget(covariant OwnerReceiptsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isVerified != widget.isVerified ||
        oldWidget.isSuspended != widget.isSuspended ||
        oldWidget.initialReceiptId != widget.initialReceiptId) {
      _initialOpened = false;
      _connect();
    }
  }

  @override
  void dispose() {
    _generation++;

    _authSubscription?.cancel();
    _profileSubscription?.cancel();
    _receiptSubscription?.cancel();

    _searchController.dispose();
    _api.dispose();

    super.dispose();
  }

  void _disconnect(String message) {
    _generation++;

    _profileSubscription?.cancel();
    _receiptSubscription?.cancel();

    if (!mounted) return;

    setState(() {
      _receipts = [];
      _selectedReceipt = null;
      _available = false;
      _serverData = false;
      _loading = false;
      _opening = false;
      _error = message;
    });
  }

  Future<void> _validateOwner() async {
    if (!_validSession || !PaymentApi.enabled) {
      throw StateError('Owner access unavailable.');
    }

    final profile = await _db
        .collection('users')
        .doc(widget.currentUserId)
        .get(const GetOptions(source: Source.server));

    if (!_validSession || !_validProfile(profile.data())) {
      throw StateError('Owner access unavailable.');
    }
  }

  Future<void> _connect() async {
    final generation = ++_generation;

    _profileSubscription?.cancel();
    _receiptSubscription?.cancel();

    setState(() {
      _receipts = [];
      _selectedReceipt = null;
      _loading = true;
      _available = false;
      _serverData = false;
      _opening = false;
      _error = null;
    });

    if (!_validSession || !PaymentApi.enabled) {
      setState(() {
        _loading = false;
      });

      return;
    }

    try {
      await _validateOwner();

      final config = await _api.getConfig();

      if (!mounted || generation != _generation || !_validSession) {
        return;
      }

      if (config['enabled'] != true ||
          config['digitalReceiptsEnabled'] != true ||
          config['currency'] != 'PHP' ||
          config['city'] != 'Oroquieta City') {
        throw StateError('Receipt services unavailable.');
      }

      setState(() {
        _available = true;
      });

      _profileSubscription = _db
          .collection('users')
          .doc(widget.currentUserId)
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

      _watchReceipts(generation);
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      _disconnect('Unable to connect to receipt services.');
    }
  }

  void _watchReceipts(int generation) {
    _receiptSubscription?.cancel();

    _receiptSubscription = _db
        .collection('receipts')
        .where('ownerId', isEqualTo: widget.currentUserId)
        .orderBy('issuedAt', descending: true)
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
              _disconnect('Live receipt records are unavailable.');

              return;
            }

            try {
              final receipts = snapshot.docs
                  .map((doc) => AppReceipt.fromMap(doc.id, doc.data()))
                  .toList();

              if (receipts.any(
                (receipt) =>
                    !receipt.isValid ||
                    receipt.ownerId != widget.currentUserId ||
                    receipt.city != 'Oroquieta City' ||
                    receipt.currency != 'PHP',
              )) {
                throw StateError('Invalid receipt records.');
              }

              setState(() {
                _receipts = receipts;
                _serverData = true;
                _loading = false;
                _error = null;
              });

              final initialId = widget.initialReceiptId;

              if (!_initialOpened &&
                  initialId != null &&
                  initialId.isNotEmpty) {
                _initialOpened = true;

                _openReceipt(initialId);
              }
            } catch (_) {
              _disconnect('Receipt records could not be validated.');
            }
          },
          onError: (Object error) {
            if (generation == _generation) {
              _disconnect('Unable to load receipt records.');
            }
          },
        );
  }

  Future<void> _openReceipt(String receiptId) async {
    if (!_canAccess || _opening) return;

    final generation = _generation;

    setState(() {
      _opening = true;
      _selectedReceipt = null;
      _error = null;
    });

    try {
      await _validateOwner();

      final receipt = await _api.getVerifiedReceipt(receiptId: receiptId);

      if (!mounted || generation != _generation || !_canAccess) {
        return;
      }

      if (!receipt.isValid ||
          receipt.id != receiptId ||
          receipt.ownerId != widget.currentUserId ||
          receipt.city != 'Oroquieta City' ||
          receipt.currency != 'PHP') {
        throw StateError('Receipt validation failed.');
      }

      setState(() {
        _selectedReceipt = receipt;
      });
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }

      setState(() {
        _selectedReceipt = null;
        _error =
            'Receipt authenticity or access '
            'could not be confirmed.';
      });
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _opening = false;
        });
      }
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

    return '${DateFormat('MMM d, yyyy - h:mm a').format(value.toUtc().add(const Duration(hours: 8)))} PHT';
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
              style: const TextStyle(color: _ivory, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary() {
    final total = _receipts.fold<int>(
      0,
      (runningTotal, receipt) => runningTotal + receipt.amountCentavos,
    );

    return _panel([
      const Icon(Icons.receipt_long_outlined, color: _gold, size: 32),

      const SizedBox(height: 16),

      const Text(
        'ISSUED PAYMENT ACKNOWLEDGMENTS',
        style: TextStyle(color: _gold, letterSpacing: 1.5, fontSize: 10),
      ),

      const SizedBox(height: 12),

      Text(
        '${_receipts.length}',
        style: const TextStyle(
          color: _ivory,
          fontSize: 36,
          fontWeight: FontWeight.w700,
        ),
      ),

      const SizedBox(height: 8),

      Text(
        _money(total),
        style: const TextStyle(
          color: _success,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
      ),

      const SizedBox(height: 12),

      const Text(
        'Totals cover loaded receipt records only. '
        'Each receipt is checked by the backend '
        'when opened.',
        style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
      ),
    ]);
  }

  Widget _filters() {
    final properties = <String, String>{};

    for (final receipt in _receipts) {
      properties[receipt.propertyId] = receipt.propertyTitle;
    }

    final selectedProperty = properties.containsKey(_propertyId)
        ? _propertyId
        : null;

    return Column(
      children: [
        TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() {
              _search = value.trim().toLowerCase();
            });
          },
          decoration: const InputDecoration(
            hintText: 'Search receipts or renters',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
        ),

        const SizedBox(height: 14),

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
      ],
    );
  }

  Widget _receiptCard(AppReceipt receipt) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _panel([
        Row(
          children: [
            const Icon(Icons.receipt_outlined, color: _gold, size: 28),

            const SizedBox(width: 12),

            Expanded(
              child: Text(
                receipt.renterName,
                style: const TextStyle(
                  color: _ivory,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        Text(
          _money(receipt.amountCentavos),
          style: const TextStyle(
            color: _success,
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 12),

        _detail('Receipt number', receipt.receiptNumber),
        _detail('Property', receipt.propertyTitle),
        _detail('Issued on', _date(receipt.issuedAt)),

        const SizedBox(height: 14),

        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _opening || !_canAccess
                ? null
                : () => _openReceipt(receipt.id),
            style: OutlinedButton.styleFrom(
              foregroundColor: _gold,
              side: const BorderSide(color: _gold),
            ),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Validate and view receipt'),
          ),
        ),
      ]),
    );
  }

  Widget _receiptDetails(AppReceipt receipt) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _panel([
          const Center(
            child: Icon(Icons.check_circle_outline, color: _success, size: 58),
          ),

          const SizedBox(height: 18),

          const Center(
            child: Text(
              'VRent.',
              style: TextStyle(
                color: _gold,
                fontFamily: 'Playfair Display',
                fontSize: 36,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const SizedBox(height: 8),

          const Center(
            child: Text(
              'PAYMENT ACKNOWLEDGMENT',
              textAlign: TextAlign.center,
              style: TextStyle(color: _ivory, letterSpacing: 1.5, fontSize: 12),
            ),
          ),

          const SizedBox(height: 24),

          Center(
            child: Text(
              _money(receipt.amountCentavos),
              style: const TextStyle(
                color: _success,
                fontSize: 36,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const SizedBox(height: 12),

          const Center(
            child: Text(
              'Backend record validated',
              style: TextStyle(color: _success, fontSize: 12),
            ),
          ),

          const SizedBox(height: 24),

          const Divider(color: _border),

          _detail('Receipt number', receipt.receiptNumber),

          _detail('Payment ID', receipt.paymentId),
          _detail('Booking ID', receipt.bookingId),
          _detail('Renter', receipt.renterName),
          _detail('Received by', receipt.ownerName),
          _detail('Property', receipt.propertyTitle),
          _detail('Address', receipt.propertyAddress),
          _detail('City', receipt.city),
          _detail('Currency', receipt.currency),

          _detail('Payment type', receipt.paymentType.label),

          _detail('Payment method', receipt.paymentMethod.label),

          if (receipt.billingPeriod.isNotEmpty)
            _detail('Billing period', receipt.billingPeriod),

          _detail(
            'Reference number',
            receipt.referenceNumber.isEmpty
                ? 'Not applicable'
                : receipt.referenceNumber,
          ),

          _detail('Date issued', _date(receipt.issuedAt)),

          const Divider(color: _border),

          const SizedBox(height: 14),

          const Text(
            'This document acknowledges a manual '
            'payment confirmed by the property owner. '
            'It is not independent proof of a bank '
            'transfer and is not a BIR tax invoice.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.6),
          ),
        ]),

        const SizedBox(height: 20),

        ReceiptExportActions(
          key: ValueKey(receipt.id),
          receiptId: receipt.id,
          currentUserId: widget.currentUserId,
          role: 'owner',
          isSuspended: widget.isSuspended,
        ),

        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _selectedReceipt = null;
            });
          },
          icon: const Icon(Icons.arrow_back),
          label: const Text('Back to issued receipts'),
        ),
      ],
    );
  }

  Widget _history() {
    final filtered = _receipts.where((receipt) {
      if (_propertyId != null && receipt.propertyId != _propertyId) {
        return false;
      }

      final searchable = [
        receipt.receiptNumber,
        receipt.renterName,
        receipt.propertyTitle,
        receipt.referenceNumber,
        receipt.billingPeriod,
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
            'PROPERTY PAYMENT RECORDS',
            style: TextStyle(color: _gold, letterSpacing: 2, fontSize: 10),
          ),

          const SizedBox(height: 10),

          const Text(
            'Issued receipts.',
            style: TextStyle(
              color: _ivory,
              fontFamily: 'Playfair Display',
              fontSize: 34,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 22),

          _summary(),

          const SizedBox(height: 24),

          _filters(),

          const SizedBox(height: 20),

          Text(
            '${filtered.length} matching receipts',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),

          const SizedBox(height: 14),

          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: Color(0xFFE57373))),
            const SizedBox(height: 14),
          ],

          if (filtered.isEmpty)
            _panel([
              const Text(
                'No matching receipts.',
                style: TextStyle(color: _muted),
              ),
            ])
          else
            ...filtered.map(_receiptCard),

          if (_receipts.length >= _limit && _limit < 200)
            OutlinedButton(
              onPressed: _opening
                  ? null
                  : () {
                      setState(() {
                        _limit = (_limit + 50).clamp(50, 200).toInt();
                      });

                      _connect();
                    },
              child: const Text('Load more receipts'),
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

            const Text(
              'Receipts unavailable',
              style: TextStyle(
                color: _ivory,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              _error ??
                  'Receipt management requires an '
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
    } else if (_loading || _opening) {
      body = const Center(child: CircularProgressIndicator(color: _gold));
    } else if (!_canAccess) {
      body = _unavailable();
    } else if (_selectedReceipt != null) {
      body = _receiptDetails(_selectedReceipt!);
    } else {
      body = _history();
    }

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: _ivory,
        title: Text(
          _selectedReceipt == null
              ? 'Issued receipts'
              : 'Payment acknowledgment',
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh receipts',
            onPressed: _loading || _opening ? null : _connect,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}
