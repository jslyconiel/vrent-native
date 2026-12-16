import 'package:material_ui/material_ui.dart';

import 'package:intl/intl.dart';

import '../models/app_notification.dart';
import '../models/notification_type.dart';

class NotificationCard extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback? onTap;

  const NotificationCard({super.key, required this.notification, this.onTap});

  static const _forest = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);
  static const _success = Color(0xFF55C995);
  static const _warning = Color(0xFFE6B85C);
  static const _danger = Color(0xFFE57373);

  IconData get _notificationIcon {
    switch (notification.type) {
      case NotificationType.bookingRequested:
        return Icons.calendar_month_outlined;

      case NotificationType.bookingApproved:
        return Icons.event_available_outlined;

      case NotificationType.bookingRejected:
      case NotificationType.bookingCancelled:
        return Icons.event_busy_outlined;

      case NotificationType.bookingActivated:
        return Icons.key_outlined;

      case NotificationType.bookingCompleted:
        return Icons.task_alt;

      case NotificationType.newMessage:
        return Icons.chat_bubble_outline;

      case NotificationType.paymentReminder:
        return Icons.account_balance_wallet_outlined;

      case NotificationType.paymentReceived:
        return Icons.payments_outlined;

      case NotificationType.receiptAvailable:
        return Icons.receipt_long_outlined;

      case NotificationType.propertyVerified:
        return Icons.verified_outlined;

      case NotificationType.propertyRestricted:
        return Icons.gpp_bad_outlined;

      case NotificationType.accountUpdate:
        return Icons.manage_accounts_outlined;

      case NotificationType.ownerAnnouncement:
        return Icons.campaign_outlined;

      case NotificationType.systemAnnouncement:
        return Icons.notifications_active_outlined;

      case NotificationType.unknown:
        return Icons.notifications_none;
    }
  }

  Color get _accentColor {
    switch (notification.type) {
      case NotificationType.bookingApproved:
      case NotificationType.bookingActivated:
      case NotificationType.bookingCompleted:
      case NotificationType.paymentReceived:
      case NotificationType.propertyVerified:
        return _success;

      case NotificationType.bookingRejected:
      case NotificationType.bookingCancelled:
      case NotificationType.propertyRestricted:
        return _danger;

      case NotificationType.paymentReminder:
        return _warning;

      default:
        return _gold;
    }
  }

  String _formatTime(DateTime? date) {
    if (date == null) {
      return 'Time unavailable';
    }

    final local = date.toLocal();
    final now = DateTime.now();
    final difference = now.difference(local);

    if (difference.isNegative) {
      return DateFormat('MMM d, h:mm a').format(local);
    }

    if (difference.inMinutes < 1) {
      return 'Just now';
    }

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    }

    if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    }

    if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    }

    if (local.year == now.year) {
      return DateFormat('MMM d, h:mm a').format(local);
    }

    return DateFormat('MMM d, yyyy').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final unread = notification.isUnread;
    final accent = _accentColor;

    return Semantics(
      button: onTap != null,
      label: unread ? 'Unread notification' : 'Read notification',
      child: Material(
        color: unread ? _elevated : _forest,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: unread ? _gold.withValues(alpha: 0.35) : _border,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: accent.withValues(alpha: 0.2)),
                  ),
                  child: Icon(_notificationIcon, color: accent, size: 24),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.type.label.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accent,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),

                          if (unread) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: _gold,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 7),

                      Text(
                        notification.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _ivory,
                          fontSize: 15,
                          height: 1.35,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        notification.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _sage,
                          fontSize: 12,
                          height: 1.6,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Row(
                        children: [
                          const Icon(Icons.access_time, size: 13, color: _sage),

                          const SizedBox(width: 5),

                          Expanded(
                            child: Text(
                              _formatTime(notification.createdAt),
                              style: const TextStyle(
                                color: _sage,
                                fontSize: 11,
                              ),
                            ),
                          ),

                          if (onTap != null)
                            const Icon(
                              Icons.chevron_right,
                              color: _gold,
                              size: 18,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
