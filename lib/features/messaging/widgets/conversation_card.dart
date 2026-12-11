import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/chat_conversation.dart';

class ConversationCard extends StatelessWidget {
  final ChatConversation conversation;
  final String currentUserId;
  final VoidCallback onTap;

  const ConversationCard({
    super.key,
    required this.conversation,
    required this.currentUserId,
    required this.onTap,
  });

  static const _forest = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  String _formatTime(DateTime? value) {
    if (value == null) return '';

    final date = value.toLocal();
    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);

    final messageDay = DateTime(date.year, date.month, date.day);

    if (messageDay == today) {
      return DateFormat('h:mm a').format(date);
    }

    if (messageDay == DateTime(now.year, now.month, now.day - 1)) {
      return 'Yesterday';
    }

    if (date.year == now.year) {
      return DateFormat('MMM d').format(date);
    }

    return DateFormat('MMM d, yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final name = conversation.otherParticipantName(currentUserId).trim();

    final unread = conversation.unreadCount(currentUserId);

    final hasUnread = unread > 0;

    final preview = conversation.lastMessage.isEmpty
        ? 'Start a conversation'
        : conversation.lastSenderId == currentUserId
        ? 'You: ${conversation.lastMessage}'
        : conversation.lastMessage;

    return Material(
      color: hasUnread ? _elevated : _forest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: hasUnread ? _gold.withValues(alpha: 0.5) : _border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: _gold.withValues(alpha: 0.3)),
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: _gold,
                  size: 26,
                ),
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
                            name.isEmpty ? 'VRent user' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _ivory,
                              fontSize: 16,
                              fontWeight: hasUnread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        Text(
                          _formatTime(conversation.updatedAt),
                          style: TextStyle(
                            color: hasUnread ? _gold : _sage,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    Row(
                      children: [
                        const Icon(
                          Icons.home_work_outlined,
                          color: _gold,
                          size: 13,
                        ),

                        const SizedBox(width: 5),

                        Expanded(
                          child: Text(
                            conversation.propertyTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _gold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 9),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: hasUnread ? _ivory : _sage,
                              fontSize: 13,
                              height: 1.4,
                              fontWeight: hasUnread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),

                        if (hasUnread) ...[
                          const SizedBox(width: 10),

                          Container(
                            constraints: const BoxConstraints(
                              minWidth: 24,
                              minHeight: 24,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _gold,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              unread > 99 ? '99+' : '$unread',
                              style: const TextStyle(
                                color: _forest,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
