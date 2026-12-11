import 'package:cloud_firestore/cloud_firestore.dart';

import 'announcement_types.dart';

class AppAnnouncement {
  final String id;
  final String authorId;
  final String authorName;
  final String authorRole;
  final String propertyId;
  final String propertyTitle;
  final String title;
  final String body;
  final AnnouncementAudience audience;
  final AnnouncementPriority priority;
  final AnnouncementStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? publishedAt;
  final DateTime? expiresAt;

  const AppAnnouncement({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.authorRole,
    required this.title,
    required this.body,
    required this.audience,
    this.propertyId = '',
    this.propertyTitle = '',
    this.priority = AnnouncementPriority.normal,
    this.status = AnnouncementStatus.draft,
    this.createdAt,
    this.updatedAt,
    this.publishedAt,
    this.expiresAt,
  });

  static const int maximumTitleLength = 150;
  static const int maximumBodyLength = 5000;

  bool get isOwnerAnnouncement => authorRole == 'owner';

  bool get isSystemAnnouncement =>
      authorRole == 'admin' || authorRole == 'superAdmin';

  bool get isDraft => status == AnnouncementStatus.draft;

  bool get isPublished => status == AnnouncementStatus.published;

  bool get isArchived => status == AnnouncementStatus.archived;

  bool get isUrgent => priority == AnnouncementPriority.urgent;

  bool get isImportant => priority == AnnouncementPriority.important;

  bool get hasProperty => propertyId.trim().isNotEmpty;

  bool get hasValidAudience {
    if (isOwnerAnnouncement) {
      return audience == AnnouncementAudience.propertyTenants &&
          hasProperty &&
          propertyTitle.trim().isNotEmpty;
    }

    if (isSystemAnnouncement) {
      return !hasProperty &&
          propertyTitle.isEmpty &&
          (audience == AnnouncementAudience.allRenters ||
              audience == AnnouncementAudience.allOwners ||
              audience == AnnouncementAudience.allUsers);
    }

    return false;
  }

  bool get isValid {
    if (id.trim().isEmpty ||
        authorId.trim().isEmpty ||
        authorName.trim().isEmpty ||
        title.trim().isEmpty ||
        title.length > maximumTitleLength ||
        body.trim().isEmpty ||
        body.length > maximumBodyLength ||
        priority == AnnouncementPriority.unknown ||
        status == AnnouncementStatus.unknown ||
        !hasValidAudience ||
        createdAt == null ||
        updatedAt == null) {
      return false;
    }

    if (updatedAt!.isBefore(createdAt!)) {
      return false;
    }

    if (isPublished && publishedAt == null) {
      return false;
    }

    if (isDraft && publishedAt != null) {
      return false;
    }

    if (publishedAt != null &&
        (publishedAt!.isBefore(createdAt!) ||
            publishedAt!.isAfter(updatedAt!))) {
      return false;
    }

    if (expiresAt != null && !expiresAt!.isAfter(publishedAt ?? createdAt!)) {
      return false;
    }

    return true;
  }

  bool isExpiredAt(DateTime now) {
    return expiresAt != null && !now.isBefore(expiresAt!);
  }

  bool isVisibleAt(DateTime now) {
    return isValid &&
        isPublished &&
        publishedAt != null &&
        !now.isBefore(publishedAt!) &&
        !isExpiredAt(now);
  }

  bool get isExpired => isExpiredAt(DateTime.now());

  bool get isVisible => isVisibleAt(DateTime.now());

  bool belongsToAuthor(String userId) =>
      userId.isNotEmpty && authorId == userId;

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

  factory AppAnnouncement.fromMap(String id, Map<String, dynamic> data) {
    return AppAnnouncement(
      id: id,
      authorId: _string(data['authorId']),
      authorName: _string(data['authorName']),
      authorRole: _string(data['authorRole']),
      propertyId: _string(data['propertyId']),
      propertyTitle: _string(data['propertyTitle']),
      title: _string(data['title']),
      body: _string(data['body']),
      audience: AnnouncementAudience.fromValue(data['audience']),
      priority: AnnouncementPriority.fromValue(data['priority']),
      status: AnnouncementStatus.fromValue(data['status']),
      createdAt: _date(data['createdAt']),
      updatedAt: _date(data['updatedAt']),
      publishedAt: _date(data['publishedAt']),
      expiresAt: _date(data['expiresAt']),
    );
  }
}
