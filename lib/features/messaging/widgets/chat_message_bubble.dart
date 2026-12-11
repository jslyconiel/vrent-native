import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/chat_message.dart';

class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String currentUserId;
  final bool showTimestamp;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.currentUserId,
    this.showTimestamp = true,
  });

  static const _forest = Color(0xFF102E25);
  static const _emerald = Color(0xFF176B45);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  String _formatTime() {
    final date = message.createdAt;

    if (date == null) return 'Sending...';

    return DateFormat('h:mm a').format(date.toLocal());
  }

  Widget _statusIcon() {
    if (message.isPending) {
      return const Icon(
        Icons.schedule_rounded,
        color: _sage,
        size: 14,
        semanticLabel: 'Sending',
      );
    }

    if (message.isRead) {
      return const Icon(
        Icons.done_all_rounded,
        color: _gold,
        size: 16,
        semanticLabel: 'Read',
      );
    }

    return const Icon(
      Icons.check_rounded,
      color: _sage,
      size: 15,
      semanticLabel: 'Sent',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!message.isValid) {
      return const SizedBox.shrink();
    }

    if (message.isSystemMessage) {
      return _buildSystemMessage();
    }

    final isMine = message.isMine(currentUserId);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 700
            ? 480.0
            : constraints.maxWidth * 0.82;

        return Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: BoxConstraints(maxWidth: maxWidth),
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 9),
            decoration: BoxDecoration(
              color: isMine ? _emerald : _elevated,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(19),
                topRight: const Radius.circular(19),
                bottomLeft: Radius.circular(isMine ? 19 : 5),
                bottomRight: Radius.circular(isMine ? 5 : 19),
              ),
              border: Border.all(color: isMine ? _emerald : _border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  message.text,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),

                if (showTimestamp || isMine) ...[
                  const SizedBox(height: 6),

                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (showTimestamp)
                        Text(
                          _formatTime(),
                          style: const TextStyle(color: _sage, fontSize: 10),
                        ),

                      if (isMine) ...[const SizedBox(width: 5), _statusIcon()],
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSystemMessage() {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: _forest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
        ),
        child: Text(
          message.text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _sage, fontSize: 12, height: 1.5),
        ),
      ),
    );
  }
}
