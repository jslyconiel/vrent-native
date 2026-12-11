class AdminStatistics {
  final int totalUsers;
  final int totalRenters;
  final int totalOwners;
  final int totalAdmins;
  final int verifiedOwners;
  final int pendingOwners;
  final int suspendedUsers;
  final int totalProperties;
  final int publishedProperties;
  final int draftProperties;
  final int totalSlots;
  final int availableSlots;

  const AdminStatistics({
    required this.totalUsers,
    required this.totalRenters,
    required this.totalOwners,
    required this.totalAdmins,
    required this.verifiedOwners,
    required this.pendingOwners,
    required this.suspendedUsers,
    required this.totalProperties,
    required this.publishedProperties,
    required this.draftProperties,
    required this.totalSlots,
    required this.availableSlots,
  });

  int get occupiedSlots =>
      (totalSlots - availableSlots).clamp(0, totalSlots).toInt();

  double get occupancyRate {
    if (totalSlots == 0) return 0;

    return occupiedSlots / totalSlots * 100;
  }

  double get verificationRate {
    final eligibleOwners = verifiedOwners + pendingOwners;

    if (eligibleOwners == 0) return 0;

    return verifiedOwners / eligibleOwners * 100;
  }

  double get publicationRate {
    if (totalProperties == 0) return 0;

    return publishedProperties / totalProperties * 100;
  }
}
