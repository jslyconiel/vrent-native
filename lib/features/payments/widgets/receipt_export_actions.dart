import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/payment_api.dart';
import '../services/receipt_export_service.dart';

class ReceiptExportActions extends StatefulWidget {
  final String receiptId;
  final String currentUserId;
  final String role;
  final bool isSuspended;

  const ReceiptExportActions({
    super.key,
    required this.receiptId,
    required this.currentUserId,
    required this.role,
    this.isSuspended = false,
  });

  @override
  State<ReceiptExportActions> createState() => _ReceiptExportActionsState();
}

class _ReceiptExportActionsState extends State<ReceiptExportActions> {
  static const _forest = Color(0xFF102E25);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _muted = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  final _service = ReceiptExportService();

  ReceiptExportAction? _activeAction;

  bool get _canAccess =>
      PaymentApi.enabled &&
      !widget.isSuspended &&
      widget.receiptId.isNotEmpty &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId &&
      (widget.role == 'owner' || widget.role == 'renter');

  bool get _busy => _activeAction != null;

  @override
  void dispose() {
    _service.dispose();

    super.dispose();
  }

  Future<void> _export(ReceiptExportAction action) async {
    if (!_canAccess || _busy) return;

    final userId = widget.currentUserId;
    final receiptId = widget.receiptId;
    final role = widget.role;

    setState(() {
      _activeAction = action;
    });

    try {
      final completed = await _service.export(
        receiptId: receiptId,
        currentUserId: userId,
        role: role,
        action: action,
      );

      if (!mounted ||
          !_canAccess ||
          widget.currentUserId != userId ||
          widget.receiptId != receiptId ||
          widget.role != role) {
        return;
      }

      final message = completed
          ? 'PDF action completed.'
          : 'PDF action canceled or unavailable.';

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to export the receipt. '
            'Check your connection and account access.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _activeAction = null;
        });
      }
    }
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required ReceiptExportAction action,
    bool primary = false,
  }) {
    final active = _activeAction == action;

    final buttonIcon = active
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon, size: 20);

    final callback = !_canAccess || _busy ? null : () => _export(action);

    if (primary) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: callback,
          style: FilledButton.styleFrom(
            backgroundColor: _gold,
            foregroundColor: _forest,
            padding: const EdgeInsets.symmetric(vertical: 17),
          ),
          icon: buttonIcon,
          label: Text(active ? 'Preparing PDF...' : label),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: callback,
        style: OutlinedButton.styleFrom(
          foregroundColor: _gold,
          side: const BorderSide(color: _gold),
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        icon: buttonIcon,
        label: Text(active ? 'Preparing PDF...' : label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (!_canAccess) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _forest,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.picture_as_pdf_outlined, color: _gold, size: 26),

                  SizedBox(width: 12),

                  Expanded(
                    child: Text(
                      'Digital receipt',
                      style: TextStyle(
                        color: _ivory,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              const Text(
                'Keep a copy of your payment '
                'acknowledgment for your records.',
                style: TextStyle(color: _muted, fontSize: 12, height: 1.6),
              ),

              const SizedBox(height: 20),

              _actionButton(
                label: 'Save PDF',
                icon: Icons.download_outlined,
                action: ReceiptExportAction.download,
                primary: true,
              ),

              const SizedBox(height: 12),

              _actionButton(
                label: 'Share receipt',
                icon: Icons.share_outlined,
                action: ReceiptExportAction.share,
              ),

              const SizedBox(height: 12),

              _actionButton(
                label: 'Print receipt',
                icon: Icons.print_outlined,
                action: ReceiptExportAction.print,
              ),

              const SizedBox(height: 16),

              const Text(
                'Receipt records are validated before '
                'each export. Only share this document '
                'with trusted recipients.',
                style: TextStyle(color: _muted, fontSize: 11, height: 1.5),
              ),
            ],
          ),
        );
      },
    );
  }
}
