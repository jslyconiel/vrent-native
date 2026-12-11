import 'package:material_ui/material_ui.dart';

import '../config/messaging_config.dart';
import '../screens/inbox_screen.dart';
import '../screens/chat_screen.dart';

class DashboardInbox extends StatelessWidget {
  final String currentUserId;
  final bool isOwner;
  final bool isSuspended;

  const DashboardInbox({
    super.key,
    required this.currentUserId,
    required this.isOwner,
    this.isSuspended = false,
  });

  bool get _enabled =>
      MessagingConfig.enabled && !isSuspended && currentUserId.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return InboxScreen(
      key: ValueKey('inbox-$currentUserId-$isOwner'),
      currentUserId: currentUserId,
      isOwner: isOwner,
      messagingEnabled: _enabled,
      onOpenConversation: (conversation) {
        if (!_enabled ||
            !conversation.isValid ||
            !conversation.isParticipant(currentUserId)) {
          return;
        }

        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ChatScreen(
              conversationId: conversation.id,
              currentUserId: currentUserId,
              messagingEnabled: _enabled,
            ),
          ),
        );
      },
    );
  }
}
