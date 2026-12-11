import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../screens/renter_payments_screen.dart';

class RenterPaymentsButton extends StatelessWidget {
  final String currentUserId;
  final bool isSuspended;

  const RenterPaymentsButton({
    super.key,
    required this.currentUserId,
    this.isSuspended = false,
  });

  static const _gold = Color(0xFFC6A15B);

  bool get _canAccess =>
      !isSuspended &&
      currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == currentUserId;

  Future<void> _openPayments(BuildContext context) async {
    if (!_canAccess) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RenterPaymentsScreen(
          currentUserId: currentUserId,
          isSuspended: isSuspended,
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
          tooltip: 'Payments and receipts',
          onPressed: _canAccess ? () => _openPayments(context) : null,
          icon: const Icon(Icons.account_balance_wallet_outlined),
          color: _gold,
          iconSize: 24,
        );
      },
    );
  }
}
