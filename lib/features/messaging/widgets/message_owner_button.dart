import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../repositories/chat_repository.dart';
import '../screens/chat_screen.dart';

class MessageOwnerButton extends StatefulWidget {
  final String propertyId;
  final String propertyTitle;
  final String ownerId;
  final String ownerName;
  final String renterId;
  final String renterName;
  final bool isPublished;
  final bool isRestricted;
  final bool ownerVerified;
  final String city;
  final bool messagingEnabled;

  const MessageOwnerButton({
    super.key,
    required this.propertyId,
    required this.propertyTitle,
    required this.ownerId,
    required this.ownerName,
    required this.renterId,
    required this.renterName,
    required this.isPublished,
    required this.isRestricted,
    required this.ownerVerified,
    required this.city,
    this.messagingEnabled = false,
  });

  @override
  State<MessageOwnerButton> createState() => _MessageOwnerButtonState();
}

class _MessageOwnerButtonState extends State<MessageOwnerButton> {
  static const _forest = Color(0xFF102E25);
  static const _gold = Color(0xFFC6A15B);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);

  bool _opening = false;

  bool get _sessionValid =>
      FirebaseAuth.instance.currentUser?.uid == widget.renterId;

  bool get _eligible =>
      _sessionValid &&
      widget.renterId.isNotEmpty &&
      widget.ownerId.isNotEmpty &&
      widget.renterId != widget.ownerId &&
      widget.propertyId.isNotEmpty &&
      widget.propertyTitle.trim().isNotEmpty &&
      widget.ownerName.trim().isNotEmpty &&
      widget.renterName.trim().isNotEmpty &&
      widget.isPublished &&
      !widget.isRestricted &&
      widget.ownerVerified &&
      widget.city == 'Oroquieta City';

  bool get _canOpen => widget.messagingEnabled && _eligible && !_opening;

  Future<void> _openConversation() async {
    if (!_canOpen) return;

    final renterId = widget.renterId;
    final propertyId = widget.propertyId;
    final ownerId = widget.ownerId;

    setState(() => _opening = true);

    try {
      final repository = ChatRepository();

      final conversationId = await repository.openPropertyConversation(
        propertyId: propertyId,
        propertyTitle: widget.propertyTitle,
        ownerId: ownerId,
        ownerName: widget.ownerName,
        renterName: widget.renterName,
      );

      if (!mounted ||
          !_eligible ||
          !widget.messagingEnabled ||
          widget.renterId != renterId ||
          widget.propertyId != propertyId ||
          widget.ownerId != ownerId) {
        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(
            conversationId: conversationId,
            currentUserId: renterId,
            messagingEnabled: widget.messagingEnabled,
          ),
        ),
      );
    } catch (_) {
      if (!mounted || !_sessionValid) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open conversation. '
            'Please try again later.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
  }

  String get _buttonLabel {
    if (_opening) return 'Opening conversation...';

    if (!widget.messagingEnabled) {
      return 'Messaging coming soon';
    }

    if (!_eligible) {
      return 'Messaging unavailable';
    }

    return 'Message owner';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton.icon(
        onPressed: _canOpen ? _openConversation : null,
        icon: _opening
            ? const SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(color: _gold, strokeWidth: 2),
              )
            : Icon(
                widget.messagingEnabled
                    ? Icons.chat_bubble_outline_rounded
                    : Icons.lock_outline_rounded,
                size: 20,
              ),
        label: Text(
          _buttonLabel,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: _gold,
          disabledForegroundColor: _sage,
          backgroundColor: _forest,
          side: BorderSide(color: _canOpen ? _gold : _border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
