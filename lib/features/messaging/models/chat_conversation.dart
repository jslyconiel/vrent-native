import 'package:cloud_firestore/cloud_firestore.dart';

class ChatConversation {
  final String id;
  final String renterId;
  final String ownerId;
  final String propertyId;
  final String propertyTitle;
  final String renterName;
  final String ownerName;
  final String lastMessage;
  final String lastSenderId;
  final int renterUnreadCount;
  final int ownerUnreadCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ChatConversation({
    required this.id,
    required this.renterId,
    required this.ownerId,
    required this.propertyId,
    required this.propertyTitle,
    required this.renterName,
    required this.ownerName,
    this.lastMessage = '',
    this.lastSenderId = '',
    this.renterUnreadCount = 0,
    this.ownerUnreadCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  List<String> get participantIds => List.unmodifiable([renterId, ownerId]);

  bool get isValid =>
      id.isNotEmpty &&
      renterId.isNotEmpty &&
      ownerId.isNotEmpty &&
      renterId != ownerId &&
      propertyId.isNotEmpty;

  bool isParticipant(String uid) =>
      uid.isNotEmpty && (uid == renterId || uid == ownerId);

  String otherParticipantId(String uid) {
    if (!isParticipant(uid)) return '';

    return uid == renterId ? ownerId : renterId;
  }

  String otherParticipantName(String uid) {
    if (!isParticipant(uid)) return '';

    return uid == renterId ? ownerName : renterName;
  }

  int unreadCount(String uid) {
    if (uid == renterId) return renterUnreadCount;
    if (uid == ownerId) return ownerUnreadCount;

    return 0;
  }

  bool hasUnreadMessages(String uid) => unreadCount(uid) > 0;

  factory ChatConversation.fromMap(String id, Map<String, dynamic> data) {
    return ChatConversation(
      id: id,
      renterId: _readString(data['renterId']),
      ownerId: _readString(data['ownerId']),
      propertyId: _readString(data['propertyId']),
      propertyTitle: _readString(data['propertyTitle']),
      renterName: _readString(data['renterName']),
      ownerName: _readString(data['ownerName']),
      lastMessage: _readString(data['lastMessage']),
      lastSenderId: _readString(data['lastSenderId']),
      renterUnreadCount: _readCount(data['renterUnreadCount']),
      ownerUnreadCount: _readCount(data['ownerUnreadCount']),
      createdAt: _readDate(data['createdAt']),
      updatedAt: _readDate(data['updatedAt']),
    );
  }

  static String _readString(dynamic value) => value is String ? value : '';

  static int _readCount(dynamic value) =>
      value is int && value >= 0 ? value : 0;

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    return null;
  }
}
