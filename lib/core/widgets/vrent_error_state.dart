import 'package:material_ui/material_ui.dart';

import 'vrent_empty_state.dart';

class VRentErrorState extends StatelessWidget {
  const VRentErrorState({
    super.key,
    this.title = 'Something went wrong',
    this.message = 'We could not load this information. Please try again.',
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return VRentEmptyState(
      icon: Icons.error_outline_rounded,
      title: title,
      message: message,
      actionLabel: onRetry == null ? null : 'Try again',
      onAction: onRetry,
    );
  }
}
