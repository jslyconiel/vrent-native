import 'package:material_ui/material_ui.dart';

import '../models/chat_conversation.dart';
import '../repositories/chat_repository.dart';
import '../widgets/conversation_card.dart';

class InboxScreen extends StatefulWidget {
  final String currentUserId;
  final bool isOwner;
  final ValueChanged<ChatConversation> onOpenConversation;

  // Keep disabled until Firestore security is validated.
  final bool messagingEnabled;

  const InboxScreen({
    super.key,
    required this.currentUserId,
    required this.isOwner,
    required this.onOpenConversation,
    this.messagingEnabled = false,
  });

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  final _searchController = TextEditingController();

  Stream<List<ChatConversation>>? _stream;

  String _query = '';
  bool _unreadOnly = false;

  @override
  void initState() {
    super.initState();
    _initializeStream();
  }

  @override
  void didUpdateWidget(covariant InboxScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isOwner != widget.isOwner ||
        oldWidget.messagingEnabled != widget.messagingEnabled) {
      _searchController.clear();
      _query = '';
      _unreadOnly = false;
      _initializeStream();
    }
  }

  void _initializeStream() {
    _stream = widget.messagingEnabled
        ? ChatRepository().watchConversations(isOwner: widget.isOwner)
        : null;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ChatConversation> _filter(List<ChatConversation> conversations) {
    final query = _query.trim().toLowerCase();

    return conversations.where((conversation) {
      if (!conversation.isParticipant(widget.currentUserId)) {
        return false;
      }

      if (_unreadOnly &&
          !conversation.hasUnreadMessages(widget.currentUserId)) {
        return false;
      }

      if (query.isEmpty) return true;

      final searchable = [
        conversation.otherParticipantName(widget.currentUserId),
        conversation.propertyTitle,
        conversation.lastMessage,
      ].join(' ').toLowerCase();

      return searchable.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _midnight,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
              child: _buildHeader(),
            ),

            if (!widget.messagingEnabled)
              Expanded(
                child: _emptyState(
                  icon: Icons.lock_outline_rounded,
                  title: 'Messaging coming soon',
                  description:
                      'Private messaging will be available '
                      'after security validation.',
                ),
              )
            else
              Expanded(
                child: StreamBuilder<List<ChatConversation>>(
                  key: ValueKey('${widget.currentUserId}-${widget.isOwner}'),
                  stream: _stream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return _emptyState(
                        icon: Icons.error_outline_rounded,
                        title: 'Unable to load messages',
                        description: 'Check your connection and try again.',
                        action: OutlinedButton(
                          onPressed: () {
                            setState(_initializeStream);
                          },
                          child: const Text('Try again'),
                        ),
                      );
                    }

                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(color: _gold),
                      );
                    }

                    final conversations = snapshot.data!
                        .where(
                          (item) => item.isParticipant(widget.currentUserId),
                        )
                        .toList();

                    final unreadCount = conversations.fold<int>(
                      0,
                      (total, conversation) =>
                          total +
                          conversation.unreadCount(widget.currentUserId),
                    );

                    final filtered = _filter(conversations);

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: _buildSearch(),
                        ),

                        const SizedBox(height: 14),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: Row(
                            children: [
                              _filterChip(
                                label: 'All messages',
                                selected: !_unreadOnly,
                                onTap: () {
                                  setState(() {
                                    _unreadOnly = false;
                                  });
                                },
                              ),

                              const SizedBox(width: 8),

                              _filterChip(
                                label: 'Unread ($unreadCount)',
                                selected: _unreadOnly,
                                onTap: () {
                                  setState(() {
                                    _unreadOnly = true;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        Expanded(
                          child: filtered.isEmpty
                              ? _emptyState(
                                  icon: Icons.forum_outlined,
                                  title: conversations.isEmpty
                                      ? 'No conversations yet'
                                      : 'No matching conversations',
                                  description: conversations.isEmpty
                                      ? widget.isOwner
                                            ? 'Renter inquiries will appear here.'
                                            : 'Contact a property owner to start chatting.'
                                      : 'Try another search or filter.',
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    22,
                                    0,
                                    22,
                                    24,
                                  ),
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, index) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    final conversation = filtered[index];

                                    return ConversationCard(
                                      key: ValueKey(conversation.id),
                                      conversation: conversation,
                                      currentUserId: widget.currentUserId,
                                      onTap: () {
                                        widget.onOpenConversation(conversation);
                                      },
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'YOUR CONVERSATIONS',
          style: TextStyle(
            color: _gold,
            fontSize: 10,
            letterSpacing: 2.5,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Messages.',
          style: TextStyle(
            color: _ivory,
            fontSize: 34,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 7),

        Text(
          widget.isOwner
              ? 'Connect with your prospective renters.'
              : 'Connect with property owners.',
          style: const TextStyle(color: _sage, fontSize: 13, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _query = value);
      },
      style: const TextStyle(color: _ivory),
      decoration: InputDecoration(
        hintText: 'Search conversations...',
        hintStyle: const TextStyle(color: _sage, fontSize: 13),
        prefixIcon: const Icon(Icons.search_rounded, color: _gold),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close_rounded, color: _sage),
              ),
        filled: true,
        fillColor: _forest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _gold),
        ),
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Flexible(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? _gold : _forest,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: selected ? _gold : _border),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? _midnight : _sage,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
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
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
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
                fontSize: 19,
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
