import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../screens/owner_payments_screen.dart';
import '../screens/owner_receipts_screen.dart';

class OwnerPaymentsButton extends StatelessWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;

  const OwnerPaymentsButton({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
  });

  static const _gold = Color(0xFFC6A15B);

  bool get _canAccess =>
      isVerified &&
      !isSuspended &&
      currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == currentUserId;

  Future<void> _openPayments(BuildContext context) async {
    if (!_canAccess) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (paymentContext) => OwnerPaymentsScreen(
          currentUserId: currentUserId,
          isVerified: isVerified,
          isSuspended: isSuspended,
          onOpenReceipt: (receiptId) async {
            if (!_canAccess || !paymentContext.mounted) {
              return;
            }

            await Navigator.of(paymentContext).push(
              MaterialPageRoute(
                builder: (_) => OwnerReceiptsScreen(
                  currentUserId: currentUserId,
                  isVerified: isVerified,
                  isSuspended: isSuspended,
                  initialReceiptId: receiptId,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        return IconButton(
          tooltip: isVerified
              ? 'Payment management'
              : 'Owner verification required',
          onPressed: _canAccess ? () => _openPayments(context) : null,
          icon: const Icon(Icons.account_balance_wallet_outlined),
          color: _gold,
          iconSize: 24,
        );
      },
    );
  }
}
