enum UserRole { renter, owner, admin, superAdmin }

class AppUser {
  final String uid;
  final String fullName;
  final String email;
  final UserRole role;
  final bool isVerified;
  final bool isSuspended;

  const AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.role,
    this.isVerified = false,
    this.isSuspended = false,
  });

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    final role = switch (data['role']) {
      'renter' => UserRole.renter,
      'owner' => UserRole.owner,
      'admin' => UserRole.admin,
      'super_admin' => UserRole.superAdmin,
      _ => throw StateError('Invalid user role'),
    };

    return AppUser(
      uid: uid,
      fullName: (data['fullName'] as String? ?? ''),
      email: (data['email'] as String? ?? ''),
      role: role,
      isVerified: data['isVerified'] == true,
      isSuspended: data['isSuspended'] == true,
    );
  }

  String get roleName {
    return switch (role) {
      UserRole.renter => 'renter',
      UserRole.owner => 'owner',
      UserRole.admin => 'admin',
      UserRole.superAdmin => 'super_admin',
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'role': roleName,
      'isVerified': isVerified,
      'isSuspended': isSuspended,
    };
  }
}
