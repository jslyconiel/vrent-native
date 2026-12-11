import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';

class ChatMessageComposer extends StatefulWidget {
  final Future<void> Function(String message) onSend;
  final bool enabled;
  final String disabledMessage;

  const ChatMessageComposer({
    super.key,
    required this.onSend,
    this.enabled = true,
    this.disabledMessage = 'Messaging is unavailable.',
  });

  @override
  State<ChatMessageComposer> createState() => _ChatMessageComposerState();
}

class _ChatMessageComposerState extends State<ChatMessageComposer> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);
  static const _danger = Color(0xFFE57373);

  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  bool _sending = false;
  String? _error;

  bool get _canSend =>
      widget.enabled && !_sending && ChatMessage.isValidText(_controller.text);

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_canSend) return;

    final original = _controller.text;
    final message = original.trim();

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await widget.onSend(message);

      if (!mounted) return;

      if (_controller.text == original) {
        _controller.clear();
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Message could not be sent. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _midnight,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: widget.enabled ? _buildComposer() : _buildDisabledState(),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    final length = _controller.text.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_error != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              _error!,
              style: const TextStyle(color: _danger, fontSize: 12),
            ),
          ),
        ],

        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                readOnly: _sending,
                minLines: 1,
                maxLines: 5,
                maxLength: ChatMessage.maximumTextLength,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(
                  color: _ivory,
                  fontSize: 14,
                  height: 1.5,
                ),
                onChanged: (_) {
                  setState(() {
                    _error = null;
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Write a message...',
                  hintStyle: const TextStyle(color: _sage, fontSize: 13),
                  counterText: '',
                  filled: true,
                  fillColor: _forest,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 17,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(23),
                    borderSide: const BorderSide(color: _border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(23),
                    borderSide: const BorderSide(color: _border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(23),
                    borderSide: const BorderSide(color: _gold),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 10),

            SizedBox(
              width: 50,
              height: 50,
              child: Material(
                color: _canSend ? _gold : _forest,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _canSend ? _send : null,
                  child: Center(
                    child: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _gold,
                            ),
                          )
                        : Icon(
                            Icons.send_rounded,
                            color: _canSend ? _midnight : _sage,
                            size: 22,
                            semanticLabel: 'Send message',
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),

        if (length >= 1800) ...[
          const SizedBox(height: 6),

          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '$length/${ChatMessage.maximumTextLength}',
              style: TextStyle(
                color: length >= ChatMessage.maximumTextLength
                    ? _danger
                    : _sage,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDisabledState() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.lock_outline_rounded, color: _sage, size: 17),

        const SizedBox(width: 8),

        Flexible(
          child: Text(
            widget.disabledMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _sage, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
