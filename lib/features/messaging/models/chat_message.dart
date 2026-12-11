import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatMessageType { text, system, unknown }

class ChatMessage {
  static const int maximumTextLength = 2000;

  final String id;
  final String conversationId;
  final String senderId;
  final String text;
  final ChatMessageType type;
  final DateTime? createdAt;
  final DateTime? readAt;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    this.type = ChatMessageType.text,
    this.createdAt,
    this.readAt,
  });

  bool get isRead => readAt != null;

  bool get isPending => createdAt == null;

  bool get isSystemMessage => type == ChatMessageType.system;

  bool get isValid =>
      id.isNotEmpty &&
      conversationId.isNotEmpty &&
      senderId.isNotEmpty &&
      type != ChatMessageType.unknown &&
      isValidText(text);

  bool isMine(String uid) => uid.isNotEmpty && senderId == uid;

  static bool isValidText(String value) {
    final normalized = value.trim();

    return normalized.isNotEmpty && normalized.length <= maximumTextLength;
  }

  factory ChatMessage.fromMap(String id, Map<String, dynamic> data) {
    return ChatMessage(
      id: id,
      conversationId: _readString(data['conversationId']),
      senderId: _readString(data['senderId']),
      text: _readString(data['text']),
      type: _readType(data['type']),
      createdAt: _readDate(data['createdAt']),
      readAt: _readDate(data['readAt']),
    );
  }

  static String _readString(dynamic value) => value is String ? value : '';

  static ChatMessageType _readType(dynamic value) {
    switch (value) {
      case 'text':
        return ChatMessageType.text;
      case 'system':
        return ChatMessageType.system;
      default:
        return ChatMessageType.unknown;
    }
  }

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    return null;
  }
}
