import '../../models/app_user.dart';

enum Permission {
  browseProperties,
  saveProperties,
  bookRoom,
  manageProperties,
  manageBookings,
  manageTenants,
  verifyOwners,
  moderateProperties,
  manageUsers,
  assignRoles,
  viewAuditLogs,
  viewBookings,
}

class RBAC {
  RBAC._();

  static const Map<UserRole, Set<Permission>> permissions = {
    UserRole.renter: {
      Permission.browseProperties,
      Permission.saveProperties,
      Permission.bookRoom,
    },
    UserRole.owner: {
      Permission.browseProperties,
      Permission.manageProperties,
      Permission.manageBookings,
      Permission.manageTenants,
    },
    UserRole.admin: {
      Permission.browseProperties,
      Permission.verifyOwners,
      Permission.moderateProperties,
      Permission.manageUsers,
      Permission.viewAuditLogs,
      Permission.viewBookings,
    },
    UserRole.superAdmin: {
      Permission.browseProperties,
      Permission.verifyOwners,
      Permission.moderateProperties,
      Permission.manageUsers,
      Permission.assignRoles,
      Permission.viewAuditLogs,
      Permission.viewBookings,
    },
  };

  static bool hasPermission(AppUser user, Permission permission) {
    if (user.isSuspended) return false;

    if (user.role == UserRole.owner &&
        !user.isVerified &&
        permission == Permission.manageProperties) {
      return false;
    }

    return permissions[user.role]?.contains(permission) ?? false;
  }
}
