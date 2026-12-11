import 'package:cloud_firestore/cloud_firestore.dart';

class AuditLog {
  final String id;
  final String actorId;
  final String actorName;
  final String actorRole;
  final String action;
  final String targetId;
  final String targetType;
  final String description;

  final dynamic previousStatus;
  final dynamic newStatus;

  final DateTime? createdAt;

  const AuditLog({
    required this.id,
    required this.actorId,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.targetId,
    required this.targetType,
    required this.description,
    required this.createdAt,
    this.previousStatus,
    this.newStatus,
  });

  factory AuditLog.fromMap(String id, Map<String, dynamic> data) {
    final timestamp = data['createdAt'];

    return AuditLog(
      id: id,
      actorId: data['actorId']?.toString() ?? '',
      actorName: data['actorName']?.toString() ?? '',
      actorRole: data['actorRole']?.toString() ?? '',
      action: data['action']?.toString() ?? '',
      targetId: data['targetId']?.toString() ?? '',
      targetType: data['targetType']?.toString() ?? '',
      description: data['description']?.toString() ?? '',
      previousStatus: data['previousStatus'],
      newStatus: data['newStatus'],
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }

  String get actionLabel {
    switch (action) {
      case 'USER_SUSPENDED':
        return 'User suspended';

      case 'USER_REACTIVATED':
        return 'User reactivated';

      case 'OWNER_VERIFIED':
        return 'Owner verified';

      case 'OWNER_VERIFICATION_REVOKED':
        return 'Owner verification revoked';

      case 'PROPERTY_RESTRICTED':
        return 'Property restricted';

      case 'PROPERTY_RESTRICTION_LIFTED':
        return 'Property restriction lifted';

      case 'ROLE_ASSIGNED':
        return 'Administrator appointed';

      case 'ROLE_CHANGED':
        return 'Administrator access revoked';

      default:
        return action.isEmpty ? 'Unknown action' : action.replaceAll('_', ' ');
    }
  }

  String get category {
    if (action.startsWith('USER_')) {
      return 'Users';
    }

    if (action.startsWith('OWNER_')) {
      return 'Verification';
    }

    if (action.startsWith('PROPERTY_')) {
      return 'Properties';
    }

    if (action.startsWith('ROLE_')) {
      return 'Roles';
    }

    return 'Other';
  }

  String get actorRoleLabel {
    switch (actorRole) {
      case 'admin':
        return 'Administrator';

      case 'super_admin':
        return 'Super Administrator';

      default:
        return actorRole;
    }
  }

  bool get isNegativeAction {
    return [
      'USER_SUSPENDED',
      'OWNER_VERIFICATION_REVOKED',
      'PROPERTY_RESTRICTED',
      'ROLE_CHANGED',
    ].contains(action);
  }

  String statusLabel(dynamic status) {
    if (status == null) {
      return 'Not recorded';
    }

    if (category == 'Roles') {
      return switch (status) {
        'renter' => 'Renter',
        'owner' => 'Property Owner',
        'admin' => 'Administrator',
        'super_admin' => 'Super Administrator',
        _ => status.toString(),
      };
    }

    if (status is! bool) {
      return status.toString();
    }

    switch (category) {
      case 'Users':
        return status ? 'Suspended' : 'Active';

      case 'Verification':
        return status ? 'Verified' : 'Unverified';

      case 'Properties':
        return status ? 'Restricted' : 'Unrestricted';

      default:
        return status ? 'True' : 'False';
    }
  }

  String get previousStatusLabel => statusLabel(previousStatus);

  String get newStatusLabel => statusLabel(newStatus);
}
