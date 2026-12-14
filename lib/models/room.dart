class Room {
  final String id;
  final String title;
  final String type;
  final String location;
  final String city;
  final String barangay;
  final String nearSchool;
  final String landmark;

  final double distanceKm;
  final int walkingMinutes;

  final String genderPolicy;
  final String utilitiesIncluded;

  final double price;

  final List<String> amenities;
  final List<String> tags;

  final int slotsAvailable;
  final int totalSlots;

  final String availableFrom;
  final int minimumStayMonths;

  final String ownerId;
  final String ownerName;
  final bool ownerVerified;

  final String description;
  final List<String> rules;

  final String imageUrl;
  final String videoUrl;

  final double latitude;
  final double longitude;

  final bool isPublished;
  final bool isBranch;
  final int branchNumber;
  final String mainPropertyId;

  // Administrative moderation fields.
  final bool isRestricted;
  final String moderationReason;

  const Room({
    required this.id,
    required this.title,
    required this.type,
    required this.location,
    required this.city,
    required this.price,
    required this.ownerId,

    this.barangay = '',
    this.nearSchool = '',
    this.landmark = '',
    this.distanceKm = 0,
    this.walkingMinutes = 0,
    this.genderPolicy = 'Mixed',
    this.utilitiesIncluded = 'Submetered',
    this.amenities = const [],
    this.tags = const [],
    this.slotsAvailable = 0,
    this.totalSlots = 0,
    this.availableFrom = '',
    this.minimumStayMonths = 1,
    this.ownerName = '',
    this.ownerVerified = false,
    this.description = '',
    this.rules = const [],
    this.imageUrl = '',
    this.videoUrl = '',
    this.latitude = 0,
    this.longitude = 0,
    this.isPublished = false,
    this.isBranch = false,
    this.branchNumber = 1,
    this.mainPropertyId = '',

    // Default values for existing properties.
    this.isRestricted = false,
    this.moderationReason = '',
  });

  // Availability status.
  bool get isAvailable => slotsAvailable > 0 && !isRestricted;

  // Administrative listing status.
  String get listingStatus {
    if (isRestricted) {
      return 'Restricted';
    }

    if (isPublished) {
      return 'Published';
    }

    return 'Draft';
  }

  // Occupancy information.
  int get occupiedSlots {
    final occupied = totalSlots - slotsAvailable;
    return occupied < 0 ? 0 : occupied;
  }

  double get occupancyRate {
    if (totalSlots <= 0) {
      return 0;
    }

    return (occupiedSlots / totalSlots).clamp(0.0, 1.0).toDouble();
  }

  // Convert Firestore data into a Room object.
  factory Room.fromMap(String id, Map<String, dynamic> map) {
    return Room(
      id: id,
      title: map['title']?.toString() ?? '',
      type: map['type']?.toString() ?? 'Private Room',
      location: map['location']?.toString() ?? '',
      city: map['city']?.toString() ?? '',
      barangay: map['barangay']?.toString() ?? '',
      nearSchool: map['nearSchool']?.toString() ?? '',
      landmark: map['landmark']?.toString() ?? '',

      distanceKm: (map['distanceKm'] as num?)?.toDouble() ?? 0,

      walkingMinutes: (map['walkingMinutes'] as num?)?.toInt() ?? 0,

      genderPolicy: map['genderPolicy']?.toString() ?? 'Mixed',

      utilitiesIncluded: map['utilitiesIncluded']?.toString() ?? 'Submetered',

      price: (map['price'] as num?)?.toDouble() ?? 0,

      amenities: _stringList(map['amenities']),

      tags: _stringList(map['tags']),

      slotsAvailable: (map['slotsAvailable'] as num?)?.toInt() ?? 0,

      totalSlots: (map['totalSlots'] as num?)?.toInt() ?? 0,

      availableFrom: map['availableFrom']?.toString() ?? '',

      minimumStayMonths: (map['minimumStayMonths'] as num?)?.toInt() ?? 1,

      ownerId: map['ownerId']?.toString() ?? '',

      ownerName: map['ownerName']?.toString() ?? '',

      ownerVerified: map['ownerVerified'] == true,

      description: map['description']?.toString() ?? '',

      rules: _stringList(map['rules']),

      imageUrl: map['imageUrl']?.toString() ?? '',

      videoUrl: map['videoUrl']?.toString() ?? '',

      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,

      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,

      isPublished: map['isPublished'] == true,
      isBranch: map['isBranch'] == true,
      branchNumber: (map['branchNumber'] as num?)?.toInt() ?? 1,
      mainPropertyId: map['mainPropertyId']?.toString() ?? '',

      // Read administrative moderation information.
      isRestricted: map['isRestricted'] == true,

      moderationReason: map['moderationReason']?.toString() ?? '',
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) {
      return [];
    }

    return value.whereType<String>().toList();
  }

  // Convert Room object into owner-editable Firestore data.
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'type': type,
      'location': location,
      'city': city,
      'barangay': barangay,
      'nearSchool': nearSchool,
      'landmark': landmark,
      'distanceKm': distanceKm,
      'walkingMinutes': walkingMinutes,
      'genderPolicy': genderPolicy,
      'utilitiesIncluded': utilitiesIncluded,
      'price': price,
      'amenities': amenities,
      'tags': tags,
      'slotsAvailable': slotsAvailable,
      'totalSlots': totalSlots,
      'availableFrom': availableFrom,
      'minimumStayMonths': minimumStayMonths,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'ownerVerified': ownerVerified,
      'description': description,
      'rules': rules,
      'imageUrl': imageUrl,
      'videoUrl': videoUrl,
      'latitude': latitude,
      'longitude': longitude,
      'isPublished': isPublished,
      'isBranch': isBranch,
      'branchNumber': branchNumber,
      'mainPropertyId': mainPropertyId,

      // Moderation fields are intentionally excluded.
      // Only authorized administrative transactions
      // should modify these fields.
    };
  }
}
