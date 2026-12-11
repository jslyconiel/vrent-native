enum AnnouncementAudience {
  propertyTenants,
  allRenters,
  allOwners,
  allUsers,
  unknown;

  static AnnouncementAudience fromValue(dynamic value) {
    for (final audience in values) {
      if (audience.name == value) {
        return audience;
      }
    }

    return unknown;
  }

  String get label {
    switch (this) {
      case propertyTenants:
        return 'Property tenants';
      case allRenters:
        return 'All renters';
      case allOwners:
        return 'All owners';
      case allUsers:
        return 'All users';
      case unknown:
        return 'Unknown audience';
    }
  }
}

enum AnnouncementPriority {
  normal,
  important,
  urgent,
  unknown;

  static AnnouncementPriority fromValue(dynamic value) {
    for (final priority in values) {
      if (priority.name == value) {
        return priority;
      }
    }

    return unknown;
  }

  String get label {
    switch (this) {
      case normal:
        return 'Normal';
      case important:
        return 'Important';
      case urgent:
        return 'Urgent';
      case unknown:
        return 'Unknown';
    }
  }
}

enum AnnouncementStatus {
  draft,
  published,
  archived,
  unknown;

  static AnnouncementStatus fromValue(dynamic value) {
    for (final status in values) {
      if (status.name == value) {
        return status;
      }
    }

    return unknown;
  }

  String get label {
    switch (this) {
      case draft:
        return 'Draft';
      case published:
        return 'Published';
      case archived:
        return 'Archived';
      case unknown:
        return 'Unknown';
    }
  }
}
