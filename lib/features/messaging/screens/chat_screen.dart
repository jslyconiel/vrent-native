import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../models/chat_conversation.dart';
import '../models/chat_message.dart';
import '../repositories/chat_repository.dart';
import '../widgets/chat_message_bubble.dart';
import '../widgets/chat_message_composer.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final String currentUserId;
  final bool messagingEnabled;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.currentUserId,
    this.messagingEnabled = true,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  final _repository = ChatRepository();
  final _scrollController = ScrollController();

  Stream<ChatConversation?>? _conversationStream;
  Stream<List<ChatMessage>>? _messageStream;

  bool _markingRead = false;
  bool _readScheduled = false;
  bool _foreground = true;
  bool _readFailed = false;

  int _messageLimit = 50;

  bool get _sessionValid =>
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _canUseMessaging => widget.messagingEnabled && _sessionValid;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _foreground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

    _initializeStreams();
  }

  void _initializeStreams() {
    if (!_canUseMessaging) {
      _conversationStream = null;
      _messageStream = null;
      return;
    }

    _conversationStream = _repository.watchConversation(widget.conversationId);

    _messageStream = _repository.watchMessages(
      widget.conversationId,
      limit: _messageLimit,
    );
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.conversationId != widget.conversationId ||
        oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.messagingEnabled != widget.messagingEnabled) {
      _messageLimit = 50;
      _readFailed = false;
      _initializeStreams();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;

    setState(() {
      _foreground = state == AppLifecycleState.resumed;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(String text) async {
    if (!_canUseMessaging) {
      throw StateError('Messaging is unavailable.');
    }

    final conversationId = widget.conversationId;

    await _repository.sendMessage(conversationId: conversationId, text: text);

    if (!mounted || conversationId != widget.conversationId) {
      return;
    }

    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  void _scheduleReadReceipts(List<ChatMessage> messages) {
    if (!_canUseMessaging ||
        !_foreground ||
        _markingRead ||
        _readScheduled ||
        _readFailed) {
      return;
    }

    final incoming = messages
        .where(
          (message) =>
              message.isValid &&
              !message.isMine(widget.currentUserId) &&
              !message.isRead &&
              !message.isPending,
        )
        .toList();

    if (incoming.isEmpty) return;

    final conversationId = widget.conversationId;
    final uid = widget.currentUserId;

    _readScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _readScheduled = false;

      if (!mounted ||
          !_canUseMessaging ||
          !_foreground ||
          _markingRead ||
          conversationId != widget.conversationId ||
          uid != widget.currentUserId ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      _markingRead = true;

      try {
        for (final message in incoming) {
          if (!mounted ||
              !_canUseMessaging ||
              !_foreground ||
              conversationId != widget.conversationId ||
              uid != widget.currentUserId ||
              ModalRoute.of(context)?.isCurrent != true) {
            break;
          }

          await _repository.markMessageRead(
            conversationId: conversationId,
            messageId: message.id,
          );
        }
      } catch (_) {
        if (mounted &&
            conversationId == widget.conversationId &&
            uid == widget.currentUserId) {
          _readFailed = true;
        }
      } finally {
        _markingRead = false;

        if (mounted) {
          setState(() {});
        }
      }
    });
  }

  void _loadOlderMessages() {
    if (!_canUseMessaging || _messageLimit >= 200) {
      return;
    }

    setState(() {
      _messageLimit += 50;

      _messageStream = _repository.watchMessages(
        widget.conversationId,
        limit: _messageLimit,
      );
    });
  }

  void _retry() {
    setState(() {
      _readFailed = false;
      _initializeStreams();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_canUseMessaging) {
      return Scaffold(
        backgroundColor: _midnight,
        appBar: AppBar(
          backgroundColor: _midnight,
          foregroundColor: _ivory,
          title: const Text('Messages'),
        ),
        body: _emptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Messaging unavailable',
          description: 'Sign in again to continue your private messages.',
        ),
      );
    }

    return StreamBuilder<ChatConversation?>(
      key: ValueKey('${widget.currentUserId}-${widget.conversationId}'),
      stream: _conversationStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: _midnight,
            appBar: AppBar(
              backgroundColor: _midnight,
              foregroundColor: _ivory,
              title: const Text('Messages'),
            ),
            body: _emptyState(
              icon: Icons.error_outline_rounded,
              title: 'Unable to open conversation',
              description: 'The conversation may be unavailable.',
              action: OutlinedButton(
                onPressed: _retry,
                child: const Text('Try again'),
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: _midnight,
            body: Center(child: CircularProgressIndicator(color: _gold)),
          );
        }

        final conversation = snapshot.data;

        if (conversation == null ||
            !conversation.isValid ||
            !conversation.isParticipant(widget.currentUserId)) {
          return Scaffold(
            backgroundColor: _midnight,
            appBar: AppBar(
              backgroundColor: _midnight,
              foregroundColor: _ivory,
              title: const Text('Messages'),
            ),
            body: _emptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Conversation unavailable',
              description: 'You cannot access this conversation.',
            ),
          );
        }

        return _buildChat(conversation);
      },
    );
  }

  Widget _buildChat(ChatConversation conversation) {
    final name = conversation.otherParticipantName(widget.currentUserId);

    final isRenter = widget.currentUserId == conversation.renterId;

    return Scaffold(
      backgroundColor: _midnight,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: _forest,
        foregroundColor: _ivory,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _gold.withValues(alpha: 0.12),
                border: Border.all(color: _gold.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.person_outline_rounded, color: _gold),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isEmpty ? 'VRent user' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _ivory,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    isRenter ? 'Property owner' : 'Renter',
                    style: const TextStyle(color: _sage, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 18),
            child: Icon(
              Icons.lock_outline_rounded,
              color: _gold,
              size: 19,
              semanticLabel: 'Private conversation',
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildPropertyBanner(conversation),

          if (_readFailed)
            Container(
              color: _forest,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Read receipts could not be updated.',
                      style: TextStyle(color: _sage, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() => _readFailed = false);
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),

          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              key: ValueKey(widget.conversationId),
              stream: _messageStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _emptyState(
                    icon: Icons.error_outline_rounded,
                    title: 'Unable to load messages',
                    description: 'Check your connection and try again.',
                    action: OutlinedButton(
                      onPressed: _retry,
                      child: const Text('Try again'),
                    ),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: _gold),
                  );
                }

                final messages = snapshot.data!
                    .where(
                      (message) =>
                          message.isValid &&
                          message.conversationId == conversation.id &&
                          conversation.isParticipant(message.senderId),
                    )
                    .toList();

                _scheduleReadReceipts(messages);

                if (messages.isEmpty) {
                  return _emptyState(
                    icon: Icons.forum_outlined,
                    title: 'Start the conversation',
                    description: isRenter
                        ? 'Ask about availability, rental terms, '
                              'or schedule a property viewing.'
                        : 'Send a friendly message to your renter.',
                  );
                }

                return _buildMessageList(messages);
              },
            ),
          ),

          ChatMessageComposer(
            key: ValueKey('${widget.currentUserId}-${widget.conversationId}'),
            enabled: _canUseMessaging,
            onSend: _sendMessage,
          ),
        ],
      ),
    );
  }

  Widget _buildPropertyBanner(ChatConversation conversation) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: const BoxDecoration(
        color: _elevated,
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.home_work_outlined, color: _gold, size: 21),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'REGARDING PROPERTY',
                  style: TextStyle(
                    color: _sage,
                    fontSize: 9,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  conversation.propertyTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _sameDay(DateTime? first, DateTime? second) {
    if (first == null || second == null) return false;

    final a = first.toLocal();
    final b = second.toLocal();

    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _dateLabel(DateTime date) {
    final local = date.toLocal();
    final now = DateTime.now();

    if (_sameDay(local, now)) return 'Today';

    final yesterday = DateTime(now.year, now.month, now.day - 1);

    if (_sameDay(local, yesterday)) {
      return 'Yesterday';
    }

    return DateFormat('MMMM d, yyyy').format(local);
  }

  Widget _buildDateDivider(DateTime date) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Row(
        children: [
          const Expanded(child: Divider(color: _border)),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              _dateLabel(date),
              style: const TextStyle(
                color: _sage,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const Expanded(child: Divider(color: _border)),
        ],
      ),
    );
  }

  Widget _buildMessageList(List<ChatMessage> messages) {
    final reachedLimit = messages.length >= _messageLimit;

    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      itemCount: messages.length + (reachedLimit ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == messages.length) {
          return Center(
            child: _messageLimit < 200
                ? TextButton.icon(
                    onPressed: _loadOlderMessages,
                    icon: const Icon(
                      Icons.history_rounded,
                      color: _gold,
                      size: 17,
                    ),
                    label: const Text(
                      'Load older messages',
                      style: TextStyle(color: _gold),
                    ),
                  )
                : const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Showing the latest 200 messages.',
                      style: TextStyle(color: _sage, fontSize: 12),
                    ),
                  ),
          );
        }

        final message = messages[index];

        final older = index + 1 < messages.length ? messages[index + 1] : null;

        final showDate =
            message.createdAt != null &&
            !_sameDay(message.createdAt, older?.createdAt);

        return Column(
          key: ValueKey(message.id),
          children: [
            if (showDate) _buildDateDivider(message.createdAt!),

            ChatMessageBubble(
              message: message,
              currentUserId: widget.currentUserId,
            ),
          ],
        );
      },
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String description,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: _forest,
                shape: BoxShape.circle,
                border: Border.all(color: _border),
              ),
              child: Icon(icon, color: _gold, size: 34),
            ),

            const SizedBox(height: 20),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ivory,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _sage, fontSize: 13, height: 1.6),
            ),

            if (action != null) ...[const SizedBox(height: 18), action],
          ],
        ),
      ),
    );
  }
}
