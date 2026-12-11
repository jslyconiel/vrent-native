import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/notification_config.dart';
import '../models/app_notification.dart';
import '../repositories/notification_repository.dart';
import '../widgets/notification_card.dart';

class NotificationCenterScreen extends StatefulWidget {
  final String currentUserId;
  final bool isSuspended;
  final bool notificationsEnabled;
  final ValueChanged<AppNotification>? onOpenNotification;

  const NotificationCenterScreen({
    super.key,
    required this.currentUserId,
    this.isSuspended = false,
    this.notificationsEnabled = false,
    this.onOpenNotification,
  });

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  final _repository = NotificationRepository();

  Stream<List<AppNotification>>? _notifications;
  Stream<int>? _unreadCount;

  bool _unreadOnly = false;
  bool _markingAll = false;

  int _limit = NotificationConfig.initialLimit;

  final Set<String> _opening = {};

  bool get _enabled =>
      widget.notificationsEnabled &&
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant NotificationCenterScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.notificationsEnabled != widget.notificationsEnabled ||
        oldWidget.isSuspended != widget.isSuspended) {
      _limit = NotificationConfig.initialLimit;
      _unreadOnly = false;
      _opening.clear();
      _connect();
    }
  }

  void _connect() {
    if (!_enabled) {
      _notifications = null;
      _unreadCount = null;
      return;
    }

    _unreadCount = _repository.watchUnreadCount();
    _connectList();
  }

  void _connectList() {
    if (!_enabled) {
      _notifications = null;
      return;
    }

    _notifications = _unreadOnly
        ? _repository.watchUnreadNotifications(limit: _limit)
        : _repository.watchNotifications(limit: _limit);
  }

  void _changeFilter(bool unreadOnly) {
    if (_unreadOnly == unreadOnly) return;

    setState(() {
      _unreadOnly = unreadOnly;
      _limit = NotificationConfig.initialLimit;
      _connectList();
    });
  }

  void _loadMore() {
    if (_limit >= NotificationConfig.maximumLimit) {
      return;
    }

    setState(() {
      final next = _limit + NotificationConfig.initialLimit;

      _limit = next > NotificationConfig.maximumLimit
          ? NotificationConfig.maximumLimit
          : next;

      _connectList();
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _markAllLoaded(List<AppNotification> items) async {
    if (!_enabled || _markingAll) return;

    final uid = widget.currentUserId;

    setState(() => _markingAll = true);

    try {
      final count = await _repository.markLoadedAsRead(items);

      if (!mounted || !_enabled || widget.currentUserId != uid) {
        return;
      }

      _showMessage(
        count == 0
            ? 'No unread notifications.'
            : 'Loaded notifications marked as read.',
      );
    } catch (_) {
      if (mounted && widget.currentUserId == uid) {
        _showMessage(
          'Some notifications could not be updated. '
          'Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _markingAll = false);
      }
    }
  }

  Future<void> _openNotification(AppNotification item) async {
    if (!_enabled ||
        !item.belongsTo(widget.currentUserId) ||
        _opening.contains(item.id)) {
      return;
    }

    final uid = widget.currentUserId;

    setState(() => _opening.add(item.id));

    try {
      final latest = await _repository.getNotification(item.id);

      if (!mounted || !_enabled || widget.currentUserId != uid) {
        return;
      }

      if (latest == null) {
        _showMessage('Notification unavailable.');
        return;
      }

      if (latest.isUnread) {
        await _repository.markAsRead(latest.id);
      }

      if (!mounted || !_enabled || widget.currentUserId != uid) {
        return;
      }

      final callback = widget.onOpenNotification;

      if (callback != null) {
        callback(latest);
      } else {
        await _showDetails(latest);
      }
    } catch (_) {
      if (mounted && widget.currentUserId == uid) {
        _showMessage('Unable to open notification. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _opening.remove(item.id));
      }
    }
  }

  Future<void> _showDetails(AppNotification item) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _forest,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  color: _gold,
                  size: 32,
                ),

                const SizedBox(height: 20),

                Text(
                  item.type.label.toUpperCase(),
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 10,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  item.title,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 16),

                SelectableText(
                  item.body,
                  style: const TextStyle(
                    color: _sage,
                    fontSize: 14,
                    height: 1.7,
                  ),
                ),

                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _gold,
                      side: const BorderSide(color: _gold),
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STAY INFORMED',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 10,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                SizedBox(height: 8),

                Text(
                  'Notifications.',
                  style: TextStyle(
                    color: _ivory,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                SizedBox(height: 8),

                Text(
                  'Your latest updates, all in one place.',
                  style: TextStyle(color: _sage, fontSize: 13),
                ),
              ],
            ),
          ),

          StreamBuilder<int>(
            stream: _unreadCount,
            builder: (context, snapshot) {
              final count = snapshot.hasError ? 0 : snapshot.data ?? 0;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: _forest,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _border),
                    ),
                    child: const Icon(
                      Icons.notifications_outlined,
                      color: _gold,
                      size: 27,
                    ),
                  ),

                  if (count > 0)
                    Positioned(
                      right: -5,
                      top: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _gold,
                          borderRadius: BorderRadius.circular(20),
                        ),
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
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _filterButton(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: _gold,
      backgroundColor: _forest,
      side: BorderSide(color: selected ? _gold : _border),
      labelStyle: TextStyle(
        color: selected ? _midnight : _sage,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _filters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Wrap(
        spacing: 10,
        children: [
          _filterButton(
            'All notifications',
            !_unreadOnly,
            () => _changeFilter(false),
          ),

          _filterButton('Unread', _unreadOnly, () => _changeFilter(true)),
        ],
      ),
    );
  }

  Widget _stateView({
    required IconData icon,
    required String title,
    required String message,
    VoidCallback? onRetry,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: _elevated,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _border),
              ),
              child: Icon(icon, color: _gold, size: 38),
            ),

            const SizedBox(height: 22),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ivory,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _sage, fontSize: 13, height: 1.6),
            ),

            if (onRetry != null) ...[
              const SizedBox(height: 20),

              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(foregroundColor: _gold),
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _notificationList() {
    return StreamBuilder<List<AppNotification>>(
      stream: _notifications,
      builder: (context, snapshot) {
        if (!_enabled) {
          return _stateView(
            icon: Icons.lock_outline,
            title: 'Notifications unavailable',
            message: 'Notification access is unavailable.',
          );
        }

        if (snapshot.hasError) {
          return _stateView(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load notifications',
            message: 'Please check your connection and try again.',
            onRetry: () => setState(_connect),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _gold));
        }

        final items = (snapshot.data ?? <AppNotification>[])
            .where(
              (item) => item.isValid && item.belongsTo(widget.currentUserId),
            )
            .toList();

        if (items.isEmpty) {
          return _stateView(
            icon: _unreadOnly ? Icons.done_all : Icons.notifications_none,
            title: _unreadOnly
                ? 'You are all caught up!'
                : 'No notifications yet',
            message: _unreadOnly
                ? 'You have no unread notifications.'
                : 'Booking updates, messages and important '
                      'announcements will appear here.',
          );
        }

        final hasUnread = items.any((item) => item.isUnread);

        final canLoadMore =
            items.length >= _limit && _limit < NotificationConfig.maximumLimit;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${items.length} notifications loaded',
                      style: const TextStyle(color: _sage, fontSize: 11),
                    ),
                  ),

                  TextButton(
                    onPressed: hasUnread && !_markingAll
                        ? () => _markAllLoaded(items)
                        : null,
                    style: TextButton.styleFrom(foregroundColor: _gold),
                    child: Text(
                      _markingAll ? 'Updating...' : 'Mark loaded as read',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                itemCount: items.length + (canLoadMore ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (index == items.length) {
                    return OutlinedButton(
                      onPressed: _loadMore,
                      style: OutlinedButton.styleFrom(foregroundColor: _gold),
                      child: const Text('Load more'),
                    );
                  }

                  final item = items[index];

                  return NotificationCard(
                    key: ValueKey(item.id),
                    notification: item,
                    onTap: _opening.contains(item.id)
                        ? null
                        : () => _openNotification(item),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _midnight,
      body: SafeArea(
        child: Column(
          children: [
            _header(),

            if (_enabled) ...[
              _filters(),

              Expanded(child: _notificationList()),
            ] else
              Expanded(
                child: _stateView(
                  icon: Icons.notifications_off_outlined,
                  title: widget.isSuspended
                      ? 'Notifications unavailable'
                      : 'Coming soon',
                  message: widget.isSuspended
                      ? 'Notification access is restricted.'
                      : 'Your booking updates, messages and '
                            'announcements will appear here '
                            'when notifications are enabled.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
