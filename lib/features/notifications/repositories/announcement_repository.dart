import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_announcement.dart';
import '../models/announcement_types.dart';

class AnnouncementRepository {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  AnnouncementRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _announcements =>
      _db.collection('announcements');

  String _requireUid() {
    final uid = _auth.currentUser?.uid;

    if (uid == null || uid.isEmpty) {
      throw StateError('Authentication required.');
    }

    return uid;
  }

  void _ensureSession(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw StateError('Authentication session changed.');
    }
  }

  void _validateId(String id) {
    if (id.trim().isEmpty ||
        id.contains('/') ||
        id == '.' ||
        id == '..' ||
        id.length > 500) {
      throw ArgumentError('Invalid document ID.');
    }
  }

  void _validateContent({
    required String title,
    required String body,
    required AnnouncementPriority priority,
    DateTime? expiresAt,
  }) {
    if (title.trim().isEmpty ||
        title.trim().length > AppAnnouncement.maximumTitleLength) {
      throw ArgumentError('Invalid announcement title.');
    }

    if (body.trim().isEmpty ||
        body.trim().length > AppAnnouncement.maximumBodyLength) {
      throw ArgumentError('Invalid announcement content.');
    }

    if (priority == AnnouncementPriority.unknown) {
      throw ArgumentError('Invalid announcement priority.');
    }

    if (expiresAt != null && !expiresAt.isAfter(DateTime.now())) {
      throw ArgumentError('Expiration must be in the future.');
    }
  }

  bool _isAdmin(String role) => role == 'admin' || role == 'superAdmin';

  bool _isSystemAudience(AnnouncementAudience audience) =>
      audience == AnnouncementAudience.allUsers ||
      audience == AnnouncementAudience.allRenters ||
      audience == AnnouncementAudience.allOwners;

  Future<Map<String, dynamic>> _getProfile(String uid) async {
    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.server));

    _ensureSession(uid);

    final data = snapshot.data();

    if (data == null || data['isSuspended'] != false) {
      throw StateError('Account access denied.');
    }

    return data;
  }

  Stream<List<AppAnnouncement>> watchMyAnnouncements({
    required String authorRole,
    AnnouncementStatus? status,
    int limit = 50,
  }) {
    final uid = _requireUid();

    if (authorRole != 'owner' && !_isAdmin(authorRole)) {
      throw ArgumentError('Invalid author role.');
    }

    if (limit < 1 || limit > 200) {
      throw ArgumentError('Invalid retrieval limit.');
    }

    if (status == AnnouncementStatus.unknown) {
      throw ArgumentError('Invalid announcement status.');
    }

    Query<Map<String, dynamic>> query = _announcements
        .where('authorId', isEqualTo: uid)
        .where('authorRole', isEqualTo: authorRole);

    if (status != null) {
      query = query.where('status', isEqualTo: status.name);
    }

    return query
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          _ensureSession(uid);

          return List<AppAnnouncement>.unmodifiable(
            snapshot.docs
                .map((doc) => AppAnnouncement.fromMap(doc.id, doc.data()))
                .where(
                  (item) =>
                      item.isValid &&
                      item.belongsToAuthor(uid) &&
                      item.authorRole == authorRole,
                ),
          );
        });
  }

  Future<AppAnnouncement?> getAnnouncement(String announcementId) async {
    final uid = _requireUid();

    _validateId(announcementId);

    final snapshot = await _announcements
        .doc(announcementId)
        .get(const GetOptions(source: Source.server));

    _ensureSession(uid);

    final data = snapshot.data();

    if (data == null) {
      return null;
    }

    final announcement = AppAnnouncement.fromMap(snapshot.id, data);

    return announcement.isValid ? announcement : null;
  }

  Future<String> createDraft({
    required String title,
    required String body,
    required AnnouncementAudience audience,
    AnnouncementPriority priority = AnnouncementPriority.normal,
    String propertyId = '',
    DateTime? expiresAt,
  }) async {
    final uid = _requireUid();

    _validateContent(
      title: title,
      body: body,
      priority: priority,
      expiresAt: expiresAt,
    );

    final profile = await _getProfile(uid);

    final role = profile['role'];
    final name = profile['fullName'];

    if (role is! String || name is! String || name.trim().isEmpty) {
      throw StateError('Invalid account profile.');
    }

    var propertyTitle = '';

    if (role == 'owner') {
      if (profile['isVerified'] != true ||
          audience != AnnouncementAudience.propertyTenants) {
        throw StateError('Owner announcement access denied.');
      }

      _validateId(propertyId);

      final property = await _db
          .collection('rooms')
          .doc(propertyId)
          .get(const GetOptions(source: Source.server));

      _ensureSession(uid);

      final data = property.data();

      if (data == null ||
          data['ownerId'] != uid ||
          data['city'] != 'Oroquieta City' ||
          data['isRestricted'] != false) {
        throw StateError('Property access denied.');
      }

      final storedTitle = data['title'];

      if (storedTitle is! String || storedTitle.trim().isEmpty) {
        throw StateError('Invalid property title.');
      }

      propertyTitle = storedTitle;
    } else if (_isAdmin(role)) {
      if (!_isSystemAudience(audience) || propertyId.isNotEmpty) {
        throw StateError('Invalid system audience.');
      }
    } else {
      throw StateError('Announcement access denied.');
    }

    _ensureSession(uid);

    final reference = _announcements.doc();

    await reference.set({
      'authorId': uid,
      'authorName': name,
      'authorRole': role,
      'propertyId': propertyId,
      'propertyTitle': propertyTitle,
      'title': title.trim(),
      'body': body.trim(),
      'audience': audience.name,
      'priority': priority.name,
      'status': 'draft',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'publishedAt': null,
      'expiresAt': expiresAt == null ? null : Timestamp.fromDate(expiresAt),
    });

    _ensureSession(uid);

    return reference.id;
  }

  Future<void> updateDraft({
    required String announcementId,
    required String title,
    required String body,
    required AnnouncementPriority priority,
    AnnouncementAudience? audience,
    DateTime? expiresAt,
  }) async {
    final uid = _requireUid();

    _validateId(announcementId);

    _validateContent(
      title: title,
      body: body,
      priority: priority,
      expiresAt: expiresAt,
    );

    final profile = await _getProfile(uid);
    final role = profile['role'];

    if (role is! String || (role != 'owner' && !_isAdmin(role))) {
      throw StateError('Announcement access denied.');
    }

    if (role == 'owner' && profile['isVerified'] != true) {
      throw StateError('Owner verification required.');
    }

    final reference = _announcements.doc(announcementId);

    await _db.runTransaction<void>((transaction) async {
      _ensureSession(uid);

      final snapshot = await transaction.get(reference);

      _ensureSession(uid);

      final data = snapshot.data();

      if (data == null ||
          data['authorId'] != uid ||
          data['authorRole'] != role ||
          data['status'] != 'draft') {
        throw StateError('Only your own drafts can be edited.');
      }

      final updates = <String, dynamic>{
        'title': title.trim(),
        'body': body.trim(),
        'priority': priority.name,
        'expiresAt': expiresAt == null ? null : Timestamp.fromDate(expiresAt),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (audience != null) {
        if (role == 'owner') {
          if (audience != AnnouncementAudience.propertyTenants) {
            throw StateError('Invalid owner audience.');
          }
        } else {
          if (!_isSystemAudience(audience)) {
            throw StateError('Invalid system audience.');
          }

          updates['audience'] = audience.name;
        }
      }

      transaction.update(reference, updates);
    });

    _ensureSession(uid);
  }

  Future<void> archiveAnnouncement(String announcementId) async {
    final uid = _requireUid();

    _validateId(announcementId);

    final profile = await _getProfile(uid);
    final role = profile['role'];

    if (role is! String || (role != 'owner' && !_isAdmin(role))) {
      throw StateError('Announcement access denied.');
    }

    if (role == 'owner' && profile['isVerified'] != true) {
      throw StateError('Owner verification required.');
    }

    final reference = _announcements.doc(announcementId);

    await _db.runTransaction<void>((transaction) async {
      _ensureSession(uid);

      final snapshot = await transaction.get(reference);

      _ensureSession(uid);

      final data = snapshot.data();

      if (data == null) {
        throw StateError('Announcement not found.');
      }

      final isAuthor = data['authorId'] == uid && data['authorRole'] == role;

      if (!isAuthor && role != 'superAdmin') {
        throw StateError('Archive access denied.');
      }

      if (data['status'] == 'archived') {
        return;
      }

      if (data['status'] != 'draft' && data['status'] != 'published') {
        throw StateError('Invalid announcement status.');
      }

      transaction.update(reference, {
        'status': 'archived',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    _ensureSession(uid);
  }
}
