import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_notification.dart';
import '../config/notification_config.dart';

class NotificationRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  NotificationRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection(NotificationConfig.collection);

  String _requireUserId() {
    final uid = _auth.currentUser?.uid;

    if (uid == null || uid.isEmpty) {
      throw StateError('Authentication required.');
    }

    return uid;
  }

  void _ensureSession(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Your session has changed. Please sign in again.');
    }
  }

  void _validateId(String id) {
    if (id.trim().isEmpty ||
        id.contains('/') ||
        id == '.' ||
        id == '..' ||
        id.length > 500) {
      throw ArgumentError('Invalid notification ID.');
    }
  }

  int _validateLimit(int limit) {
    if (limit < 1 || limit > NotificationConfig.maximumLimit) {
      throw ArgumentError('Invalid notification limit.');
    }

    return limit;
  }

  Stream<List<AppNotification>> watchNotifications({
    int limit = NotificationConfig.initialLimit,
  }) {
    final uid = _requireUserId();
    final safeLimit = _validateLimit(limit);

    return _notifications
        .where('recipientId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(safeLimit)
        .snapshots()
        .map((snapshot) {
          _ensureSession(uid);

          final notifications = snapshot.docs
              .map((doc) => AppNotification.fromMap(doc.id, doc.data()))
              .where((item) => item.isValid && item.belongsTo(uid))
              .toList();

          return List<AppNotification>.unmodifiable(notifications);
        });
  }

  Stream<int> watchUnreadCount() {
    final uid = _requireUserId();

    return _notifications
        .where('recipientId', isEqualTo: uid)
        .where('readAt', isNull: true)
        .snapshots()
        .map((snapshot) {
          _ensureSession(uid);

          return snapshot.docs
              .map((doc) => AppNotification.fromMap(doc.id, doc.data()))
              .where(
                (item) => item.isValid && item.belongsTo(uid) && item.isUnread,
              )
              .length;
        });
  }

  Stream<List<AppNotification>> watchUnreadNotifications({
    int limit = NotificationConfig.initialLimit,
  }) {
    final uid = _requireUserId();
    final safeLimit = _validateLimit(limit);

    return _notifications
        .where('recipientId', isEqualTo: uid)
        .where('readAt', isNull: true)
        .orderBy('createdAt', descending: true)
        .limit(safeLimit)
        .snapshots()
        .map((snapshot) {
          _ensureSession(uid);

          return List<AppNotification>.unmodifiable(
            snapshot.docs
                .map((doc) => AppNotification.fromMap(doc.id, doc.data()))
                .where(
                  (item) =>
                      item.isValid && item.belongsTo(uid) && item.isUnread,
                ),
          );
        });
  }

  Future<AppNotification?> getNotification(String notificationId) async {
    final uid = _requireUserId();

    _validateId(notificationId);

    final snapshot = await _notifications
        .doc(notificationId)
        .get(const GetOptions(source: Source.server));

    _ensureSession(uid);

    final data = snapshot.data();

    if (!snapshot.exists || data == null) {
      return null;
    }

    final notification = AppNotification.fromMap(snapshot.id, data);

    if (!notification.belongsTo(uid)) {
      throw StateError('Notification access denied.');
    }

    return notification.isValid ? notification : null;
  }

  Future<void> markAsRead(String notificationId) async {
    final uid = _requireUserId();

    _validateId(notificationId);

    final reference = _notifications.doc(notificationId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSession(uid);

      final snapshot = await transaction.get(reference);

      _ensureSession(uid);

      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        return;
      }

      if (data['recipientId'] != uid) {
        throw StateError('Notification access denied.');
      }

      if (data['readAt'] != null) {
        return;
      }

      transaction.update(reference, {'readAt': FieldValue.serverTimestamp()});
    });

    _ensureSession(uid);
  }

  Future<int> markLoadedAsRead(Iterable<AppNotification> notifications) async {
    final uid = _requireUserId();

    final ids = notifications
        .where((item) => item.isValid && item.belongsTo(uid) && item.isUnread)
        .map((item) => item.id)
        .toSet()
        .take(NotificationConfig.maximumLimit);

    var processed = 0;

    for (final id in ids) {
      _ensureSession(uid);

      await markAsRead(id);

      processed++;
    }

    return processed;
  }
}
