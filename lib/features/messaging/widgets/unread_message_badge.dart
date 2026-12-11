import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/messaging_config.dart';
import '../models/chat_conversation.dart';
import '../repositories/chat_repository.dart';

class UnreadMessageBadge extends StatefulWidget {
  final String currentUserId;
  final bool isOwner;
  final bool isSuspended;
  final Widget child;

  const UnreadMessageBadge({
    super.key,
    required this.currentUserId,
    required this.isOwner,
    required this.child,
    this.isSuspended = false,
  });

  @override
  State<UnreadMessageBadge> createState() => _UnreadMessageBadgeState();
}

class _UnreadMessageBadgeState extends State<UnreadMessageBadge> {
  static const _gold = Color(0xFFC6A15B);
  static const _midnight = Color(0xFF081F19);

  Stream<List<ChatConversation>>? _stream;

  bool get _enabled =>
      MessagingConfig.enabled &&
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _initializeStream();
  }

  @override
  void didUpdateWidget(covariant UnreadMessageBadge oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isOwner != widget.isOwner ||
        oldWidget.isSuspended != widget.isSuspended) {
      _initializeStream();
    }
  }

  void _initializeStream() {
    _stream = _enabled
        ? ChatRepository().watchConversations(isOwner: widget.isOwner)
        : null;
  }

  int _countUnread(List<ChatConversation> conversations) {
    var total = 0;

    for (final conversation in conversations) {
      if (!conversation.isValid ||
          !conversation.isParticipant(widget.currentUserId)) {
        continue;
      }

      total += conversation.unreadCount(widget.currentUserId);
    }

    return total;
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled || _stream == null) {
      return widget.child;
    }

    return StreamBuilder<List<ChatConversation>>(
      key: ValueKey('${widget.currentUserId}-${widget.isOwner}'),
      stream: _stream,
      builder: (context, snapshot) {
        if (!_enabled || snapshot.hasError || !snapshot.hasData) {
          return widget.child;
        }

        final count = _countUnread(snapshot.data!);

        if (count <= 0) {
          return widget.child;
        }

        return Semantics(
          label: '$count unread messages',
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.child,

              Positioned(
                top: -7,
                right: -10,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 19,
                    minHeight: 19,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _gold,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _midnight, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: _midnight,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
