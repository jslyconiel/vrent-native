import 'package:cloud_firestore/cloud_firestore.dart';

import 'notification_type.dart';

class AppNotification {
  final String id;
  final String recipientId;
  final String senderId;
  final String title;
  final String body;
  final NotificationType type;
  final String referenceId;
  final String propertyId;
  final DateTime? createdAt;
  final DateTime? readAt;

  const AppNotification({
    required this.id,
    required this.recipientId,
    required this.title,
    required this.body,
    required this.type,
    this.senderId = '',
    this.referenceId = '',
    this.propertyId = '',
    this.createdAt,
    this.readAt,
  });

  bool get isRead => readAt != null;

  bool get isUnread => !isRead;

  bool get hasReference => referenceId.trim().isNotEmpty;

  bool get hasProperty => propertyId.trim().isNotEmpty;

  bool get isValid =>
      id.trim().isNotEmpty &&
      recipientId.trim().isNotEmpty &&
      title.trim().isNotEmpty &&
      title.length <= 150 &&
      body.trim().isNotEmpty &&
      body.length <= 2000 &&
      type != NotificationType.unknown &&
      createdAt != null &&
      (readAt == null || !readAt!.isBefore(createdAt!));

  bool belongsTo(String userId) => userId.isNotEmpty && recipientId == userId;

  static String _string(dynamic value) => value is String ? value : '';

  static DateTime? _date(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  factory AppNotification.fromMap(String id, Map<String, dynamic> data) {
    return AppNotification(
      id: id,
      recipientId: _string(data['recipientId']),
      senderId: _string(data['senderId']),
      title: _string(data['title']),
      body: _string(data['body']),
      type: NotificationType.fromValue(data['type']),
      referenceId: _string(data['referenceId']),
      propertyId: _string(data['propertyId']),
      createdAt: _date(data['createdAt']),
      readAt: _date(data['readAt']),
    );
  }
}
