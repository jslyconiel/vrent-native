import 'package:material_ui/material_ui.dart';

import 'vrent_empty_state.dart';

abstract final class VRentFeatureStates {
  static Widget properties({VoidCallback? onRefresh}) {
    return VRentEmptyState(
      icon: Icons.home_work_outlined,
      title: 'No properties found',
      message:
          'No matching properties are currently available '
          'in Oroquieta City. Try adjusting your filters.',
      actionLabel: 'Refresh properties',
      onAction: onRefresh,
    );
  }

  static Widget saved({VoidCallback? onExplore}) {
    return VRentEmptyState(
      icon: Icons.favorite_border_rounded,
      title: 'Your favorites start here',
      message:
          'Save properties you like so you can easily '
          'find them again.',
      actionLabel: 'Explore properties',
      onAction: onExplore,
    );
  }

  static Widget bookings({VoidCallback? onExplore}) {
    return VRentEmptyState(
      icon: Icons.calendar_month_outlined,
      title: 'No bookings yet',
      message:
          'Your booking requests and tenancy updates '
          'will appear here.',
      actionLabel: 'Find a property',
      onAction: onExplore,
    );
  }

  static Widget ownerProperties({VoidCallback? onCreate}) {
    return VRentEmptyState(
      icon: Icons.add_home_outlined,
      title: 'List your first property',
      message:
          'Create a property listing and manage your '
          'boarding house through VRent.',
      actionLabel: 'Add property',
      onAction: onCreate,
    );
  }

  static Widget applicants() {
    return const VRentEmptyState(
      icon: Icons.people_outline_rounded,
      title: 'No applicants yet',
      message: 'New booking applications will appear here.',
    );
  }

  static Widget tenants() {
    return const VRentEmptyState(
      icon: Icons.groups_outlined,
      title: 'No active tenants',
      message: 'Your active tenancies will appear here.',
    );
  }

  static Widget messages() {
    return const VRentEmptyState(
      icon: Icons.chat_bubble_outline_rounded,
      title: 'No conversations yet',
      message:
          'Your conversations with renters or property '
          'owners will appear here.',
    );
  }

  static Widget notifications() {
    return VRentEmptyState(
      assetPath: 'assets/icons/bell_notifications.png',
      title: 'You are all caught up',
      message:
          'New notifications and important updates '
          'will appear here.',
    );
  }

  static Widget announcements() {
    return const VRentEmptyState(
      icon: Icons.campaign_outlined,
      title: 'No announcements',
      message:
          'Important announcements will appear here '
          'when they become available.',
    );
  }

  static Widget payments() {
    return const VRentEmptyState(
      icon: Icons.account_balance_wallet_outlined,
      title: 'No payment records',
      message:
          'Authorized billing and payment records '
          'will appear here.',
    );
  }

  static Widget receipts() {
    return const VRentEmptyState(
      icon: Icons.receipt_long_outlined,
      title: 'No receipts yet',
      message:
          'Verified payment acknowledgments '
          'will appear here.',
    );
  }

  static Widget unavailable() {
    return const VRentEmptyState(
      icon: Icons.lock_outline_rounded,
      title: 'Feature unavailable',
      message:
          'This feature is currently unavailable. '
          'Please check again later.',
    );
  }

  static Widget offline({VoidCallback? onRetry}) {
    return VRentEmptyState(
      icon: Icons.wifi_off_rounded,
      title: 'Connection unavailable',
      message: 'Check your internet connection and try again.',
      actionLabel: 'Retry connection',
      onAction: onRetry,
    );
  }
}
