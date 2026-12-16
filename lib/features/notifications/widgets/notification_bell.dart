import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/notification_config.dart';
import '../models/app_notification.dart';
import '../repositories/notification_repository.dart';
import '../screens/notification_center_screen.dart';

class NotificationBell extends StatefulWidget {
  final String currentUserId;
  final bool isSuspended;
  final double size;
  final ValueChanged<AppNotification>? onOpenNotification;

  const NotificationBell({
    super.key,
    required this.currentUserId,
    this.isSuspended = false,
    this.size = 48,
    this.onOpenNotification,
  });

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _gold = Color(0xFFC6A15B);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  final _repository = NotificationRepository();

  Stream<int>? _unreadCount;

  bool _opening = false;

  bool get _validSession =>
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _enabled => NotificationConfig.enabled && _validSession;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant NotificationBell oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isSuspended != widget.isSuspended) {
      _connect();
    }
  }

  void _connect() {
    _unreadCount = _enabled ? _repository.watchUnreadCount() : null;
  }

  Future<void> _openNotifications() async {
    if (!_validSession || _opening) return;

    setState(() => _opening = true);

    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => NotificationCenterScreen(
            currentUserId: widget.currentUserId,
            isSuspended: widget.isSuspended,
            notificationsEnabled: _enabled,
            onOpenNotification: widget.onOpenNotification,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
  }

  Widget _buildBell(int unreadCount) {
    final count = _enabled ? unreadCount : 0;

    return Semantics(
      button: true,
      enabled: _validSession,
      label: count > 0 ? 'Notifications, $count unread' : 'Notifications',
      child: Tooltip(
        message: count > 0 ? '$count unread notifications' : 'Notifications',
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: _forest,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _validSession && !_opening ? _openNotifications : null,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: count > 0 ? _gold.withValues(alpha: 0.4) : _border,
                    ),
                  ),
                  child: Icon(
                    count > 0
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_outlined,
                    color: _validSession ? _gold : _sage,
                    size: 24,
                  ),
                ),
              ),
            ),

            if (count > 0)
              Positioned(
                top: -5,
                right: -5,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 20,
                      minHeight: 20,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _gold,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _midnight, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: _midnight,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) {
      return _buildBell(0);
    }

    return StreamBuilder<int>(
      key: ValueKey(widget.currentUserId),
      stream: _unreadCount,
      builder: (context, snapshot) {
        final count = snapshot.hasError ? 0 : snapshot.data ?? 0;

        return _buildBell(count);
      },
    );
  }
}
