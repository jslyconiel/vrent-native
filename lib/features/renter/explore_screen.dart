import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/room.dart';
import '../../repositories/room_repository.dart';

import '../../shared/widgets/room_card.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_empty_state.dart';

import '../maps/data/oroquieta_landmarks.dart';

import '../maps/models/landmark_directory_entry.dart';
import '../maps/models/nearby_search_radius.dart';
import '../maps/models/property_search_origin.dart';
import '../maps/models/property_sort_option.dart';

import '../maps/services/location_controller.dart';
import '../maps/services/landmark_property_search_service.dart';
import '../maps/services/property_sort_service.dart';

import '../maps/widgets/nearby_search_panel.dart';
import '../maps/widgets/landmark_property_search_panel.dart';
import '../maps/widgets/property_sort_selector.dart';

import '../maps/adapters/room_map_adapter.dart';
import '../maps/models/property_map_item.dart';
import '../maps/widgets/open_property_map_button.dart';

import 'room_details_screen.dart';

// ==========================================
// PROPERTY DISCOVERY MODES
// ==========================================

enum _DiscoveryMode { all, currentLocation, landmark }

// ==========================================
// EXPLORE SCREEN
// ==========================================

class ExploreScreen extends StatefulWidget {
  final AppUser user;

  final bool favoritesOnly;

  const ExploreScreen({
    super.key,
    required this.user,
    this.favoritesOnly = false,
  });

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _repository = RoomRepository();

  final _searchController = TextEditingController();

  final _locationController = LocationController();

  final _locationSearchService = const LandmarkPropertySearchService();

  final _sortService = const PropertySortService();

  late Stream<List<Room>> _roomsStream;

  late Stream<Set<String>> _favoritesStream;

  final Set<String> _saving = {};

  String _search = '';

  String _type = 'All';

  double _budget = 15000;

  bool _availableOnly = false;

  bool _verifiedOnly = false;

  bool _showFilters = false;

  _DiscoveryMode _discoveryMode = _DiscoveryMode.all;

  NearbySearchRadius _radius = NearbySearchRadius.defaultRadius;

  PropertySortOption _sortOption = PropertySortOption.defaultOption;

  LandmarkDirectoryEntry? _selectedLandmark;

  static const _types = [
    'All',
    'Private Room',
    'Studio',
    'Dormitory Bed',
    'Shared Room',
    'Boarding House',
    'Apartment',
  ];

  // ==========================================
  // LIFECYCLE
  // ==========================================

  @override
  void initState() {
    super.initState();

    _roomsStream = _repository.watchPublishedRooms();

    _favoritesStream = _repository.watchFavorites(widget.user.uid);

    _locationController.addListener(_onLocationChanged);
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.user.uid != widget.user.uid) {
      _roomsStream = _repository.watchPublishedRooms();

      _favoritesStream = _repository.watchFavorites(widget.user.uid);

      _saving.clear();

      _resetFilters();
    }

    if (oldWidget.favoritesOnly != widget.favoritesOnly &&
        widget.favoritesOnly) {
      _changeDiscoveryMode(_DiscoveryMode.all);
    }
  }

  @override
  void dispose() {
    _locationController.removeListener(_onLocationChanged);

    _locationController.dispose();

    _searchController.dispose();

    super.dispose();
  }

  void _onLocationChanged() {
    if (!mounted) return;

    setState(() {
      if (_discoveryMode == _DiscoveryMode.currentLocation &&
          _locationController.hasLocation) {
        _sortOption = PropertySortOption.nearest;
      }
    });
  }

  // ==========================================
  // DISPLAY HELPERS
  // ==========================================

  String get _firstName {
    final name = widget.user.fullName.trim();

    if (name.isEmpty) return 'there';

    return name.split(RegExp(r'\s+')).first;
  }

  String _peso(double amount) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 0,
    ).format(amount);
  }

  // ==========================================
  // SEARCH ORIGIN
  // ==========================================

  PropertySearchOrigin? get _searchOrigin {
    if (widget.favoritesOnly) {
      return null;
    }

    switch (_discoveryMode) {
      case _DiscoveryMode.all:
        return null;

      case _DiscoveryMode.currentLocation:
        final location = _locationController.location;

        if (!_locationController.hasLocation ||
            location == null ||
            !location.point.hasLocation) {
          return null;
        }

        return PropertySearchOrigin.currentLocation(point: location.point);

      case _DiscoveryMode.landmark:
        final selected = _selectedLandmark;

        if (selected == null) {
          return null;
        }

        final landmark = OroquietaLandmarks.findById(selected.id);

        if (landmark == null ||
            !_locationSearchService.canUseLandmark(landmark)) {
          return null;
        }

        return _locationSearchService.createOrigin(landmark);
    }
  }

  bool get _requiresLocation =>
      !widget.favoritesOnly && _discoveryMode != _DiscoveryMode.all;

  // ==========================================
  // DISCOVERY MODE
  // ==========================================

  void _changeDiscoveryMode(_DiscoveryMode mode) {
    if (_discoveryMode == mode) {
      return;
    }

    setState(() {
      _discoveryMode = mode;

      _selectedLandmark = null;

      _sortOption = PropertySortOption.defaultOption;
    });

    _locationController.clearLocation();
  }

  Future<void> _requestCurrentLocation() async {
    if (_discoveryMode != _DiscoveryMode.currentLocation) {
      return;
    }

    await _locationController.requestLocation();
  }

  void _clearCurrentLocation() {
    _locationController.clearLocation();

    setState(() {
      _sortOption = PropertySortOption.defaultOption;
    });
  }

  void _selectLandmark(LandmarkDirectoryEntry landmark) {
    final entry = OroquietaLandmarks.findById(landmark.id);

    if (entry == null || !_locationSearchService.canUseLandmark(entry)) {
      return;
    }

    setState(() {
      _selectedLandmark = entry;

      _sortOption = PropertySortOption.nearest;
    });
  }

  void _clearLandmark() {
    setState(() {
      _selectedLandmark = null;

      _sortOption = PropertySortOption.defaultOption;
    });
  }

  void _changeRadius(NearbySearchRadius radius) {
    setState(() {
      _radius = radius;
    });
  }

  // ==========================================
  // BASIC PROPERTY FILTERS
  // ==========================================

  List<Room> _filterRooms(List<Room> rooms, Set<String> favorites) {
    final query = _search.trim().toLowerCase();

    return rooms.where((room) {
      if (!room.isPublished ||
          room.isRestricted ||
          room.city != 'Oroquieta City' ||
          !room.price.isFinite ||
          room.price <= 0) {
        return false;
      }

      if (widget.favoritesOnly && !favorites.contains(room.id)) {
        return false;
      }

      final searchable = [
        room.title,
        room.location,
        room.city,
        room.barangay,
        room.nearSchool,
        room.landmark,
        room.description,
        room.type,
        ...room.amenities,
        ...room.tags,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchable.contains(query);

      final matchesType =
          _type == 'All' ||
          room.type.trim().toLowerCase() == _type.toLowerCase();

      final matchesBudget = _budget >= 15000 || room.price <= _budget;

      final matchesAvailability = !_availableOnly || room.slotsAvailable > 0;

      final matchesVerification = !_verifiedOnly || room.ownerVerified;

      return matchesSearch &&
          matchesType &&
          matchesBudget &&
          matchesAvailability &&
          matchesVerification;
    }).toList();
  }

  // ==========================================
  // RESET AND RELOAD
  // ==========================================

  void _resetFilters() {
    _searchController.clear();

    setState(() {
      _search = '';

      _type = 'All';

      _budget = 15000;

      _availableOnly = false;

      _verifiedOnly = false;

      _discoveryMode = _DiscoveryMode.all;

      _selectedLandmark = null;

      _radius = NearbySearchRadius.defaultRadius;

      _sortOption = PropertySortOption.defaultOption;
    });

    _locationController.clearLocation();
  }

  void _reload() {
    setState(() {
      _roomsStream = _repository.watchPublishedRooms();

      _favoritesStream = _repository.watchFavorites(widget.user.uid);
    });
  }

  // ==========================================
  // FAVORITES
  // ==========================================

  Future<void> _toggleFavorite(String roomId, bool isSaved) async {
    if (_saving.contains(roomId)) {
      return;
    }

    _saving.add(roomId);

    final uid = widget.user.uid;

    try {
      await _repository.toggleFavorite(
        uid: uid,
        roomId: roomId,
        isSaved: isSaved,
      );
    } catch (_) {
      if (!mounted || widget.user.uid != uid) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update saved properties.')),
      );
    } finally {
      _saving.remove(roomId);
    }
  }

  // ==========================================
  // PROPERTY DETAILS
  // ==========================================

  void _openDetails(Room room) {
    if (!room.isPublished ||
        room.isRestricted ||
        room.city != 'Oroquieta City') {
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) {
          return RoomDetailsScreen(room: room);
        },
      ),
    );
  }

  // ==========================================
  // MAIN LAYOUT
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;

        return SingleChildScrollView(
          padding: EdgeInsets.all(wide ? 32 : 18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildGreeting(wide),

                  const SizedBox(height: 24),

                  if (!widget.favoritesOnly) ...[
                    _buildHero(wide),

                    const SizedBox(height: 26),
                  ],

                  _buildSearch(),

                  const SizedBox(height: 18),

                  _buildCategories(),

                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _showFilters
                        ? Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: _buildFilters(),
                          )
                        : const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 24),

                  if (!widget.favoritesOnly) ...[
                    _buildDiscoveryModes(),

                    const SizedBox(height: 18),
                  ],

                  _buildListings(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // GREETING
  // ==========================================

  Widget _buildGreeting(bool wide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.favoritesOnly
              ? 'YOUR PERSONAL COLLECTION'
              : 'THE LIVING COLLECTION',
          style: AppTheme.eyebrow(),
        ),

        const SizedBox(height: 12),

        Text(
          widget.favoritesOnly
              ? 'Spaces worth saving.'
              : 'Welcome, $_firstName.',
          style: AppTheme.editorial(fontSize: wide ? 44 : 34),
        ),

        const SizedBox(height: 10),

        Text(
          widget.favoritesOnly
              ? 'Revisit the places that caught '
                    'your attention.'
              : 'Discover a place that feels like home.',
          style: const TextStyle(
            color: AppColors.sage,
            fontSize: 14,
            height: 1.6,
          ),
        ),

        const SizedBox(height: 12),

        const Row(
          children: [
            Icon(Icons.location_on_outlined, color: AppColors.gold, size: 18),

            SizedBox(width: 6),

            Expanded(
              child: Text(
                'Oroquieta City, Misamis Occidental',
                style: TextStyle(color: AppColors.champagne, fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // PREMIUM HERO
  // ==========================================

  Widget _buildHero(bool wide) {
    return SizedBox(
      height: wide ? 320 : 260,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/hero.jpg',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  decoration: const BoxDecoration(
                    gradient: AppColors.emeraldGradient,
                  ),
                );
              },
            ),

            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0xF2081F19),
                    Color(0xAA081F19),
                    Color(0x22081F19),
                  ],
                ),
              ),
            ),

            Positioned(
              left: wide ? 38 : 22,
              right: 22,
              bottom: wide ? 36 : 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DISCOVER YOUR NEXT CHAPTER', style: AppTheme.eyebrow()),

                  const SizedBox(height: 14),

                  Text(
                    'Find your kind\nof home.',
                    style: AppTheme.editorial(fontSize: wide ? 48 : 34),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Thoughtful spaces for '
                    'everyday living.',
                    style: TextStyle(color: AppColors.champagne, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // SEARCH BAR
  // ==========================================

  Widget _buildSearch() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _search = value);
            },
            decoration: InputDecoration(
              hintText: 'Search rooms, locations, schools...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();

                        setState(() {
                          _search = '';
                        });
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
        ),

        const SizedBox(width: 12),

        Material(
          color: _showFilters ? AppColors.gold : AppColors.elevated,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              setState(() {
                _showFilters = !_showFilters;
              });
            },
            child: SizedBox(
              width: 58,
              height: 58,
              child: Icon(
                Icons.tune_rounded,
                color: _showFilters ? AppColors.background : AppColors.gold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // PROPERTY CATEGORIES
  // ==========================================

  Widget _buildCategories() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _types.map((type) {
          final selected = _type == type;

          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ChoiceChip(
              label: Text(type == 'All' ? 'All spaces' : type),
              selected: selected,
              showCheckmark: false,
              selectedColor: AppColors.gold,
              backgroundColor: AppColors.surface,
              labelStyle: TextStyle(
                color: selected ? AppColors.background : AppColors.sage,
                fontWeight: FontWeight.w700,
              ),
              side: BorderSide(
                color: selected ? AppColors.gold : AppColors.border,
              ),
              onSelected: (_) {
                setState(() {
                  _type = type;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  // ==========================================
  // BUDGET AND PREFERENCE FILTERS
  // ==========================================

  Widget _buildFilters() {
    return GlassPanel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Refine your search',
                  style: AppTheme.editorial(fontSize: 25),
                ),
              ),

              TextButton(onPressed: _resetFilters, child: const Text('Reset')),
            ],
          ),

          const SizedBox(height: 20),

          const Text(
            'Monthly budget',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),

          const SizedBox(height: 10),

          Text(
            _budget >= 15000 ? 'Any budget' : 'Up to ${_peso(_budget)}',
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),

          Slider(
            value: _budget,
            min: 500,
            max: 15000,
            divisions: 29,
            activeColor: AppColors.gold,
            label: _budget >= 15000 ? 'Any' : _peso(_budget),
            onChanged: (value) {
              setState(() {
                _budget = value;
              });
            },
          ),

          const Divider(),

          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available spaces only'),
              subtitle: const Text('Hide fully occupied properties'),
              value: _availableOnly,
              onChanged: (value) {
                setState(() {
                  _availableOnly = value;
                });
              },
            ),
          ),

          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Verified owners only'),
              subtitle: const Text('Show listings marked as owner verified'),
              value: _verifiedOnly,
              onChanged: (value) {
                setState(() {
                  _verifiedOnly = value;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // LOCATION DISCOVERY MODES
  // ==========================================

  Widget _buildDiscoveryModes() {
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.elevated,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.travel_explore_rounded,
                  color: AppColors.gold,
                  size: 25,
                ),
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Location discovery',
                      style: TextStyle(
                        color: AppColors.ivory,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    SizedBox(height: 4),

                    Text(
                      'Find properties around '
                      'your preferred location',
                      style: TextStyle(color: AppColors.sage, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 340;

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _modeButton(
                      mode: _DiscoveryMode.all,
                      icon: Icons.apartment_rounded,
                      label: 'All properties',
                    ),

                    const SizedBox(height: 8),

                    _modeButton(
                      mode: _DiscoveryMode.currentLocation,
                      icon: Icons.my_location_rounded,
                      label: 'Near me',
                    ),

                    const SizedBox(height: 8),

                    _modeButton(
                      mode: _DiscoveryMode.landmark,
                      icon: Icons.school_outlined,
                      label: 'Landmark',
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(
                    child: _modeButton(
                      mode: _DiscoveryMode.all,
                      icon: Icons.apartment_rounded,
                      label: 'All properties',
                    ),
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: _modeButton(
                      mode: _DiscoveryMode.currentLocation,
                      icon: Icons.my_location_rounded,
                      label: 'Near me',
                    ),
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: _modeButton(
                      mode: _DiscoveryMode.landmark,
                      icon: Icons.school_outlined,
                      label: 'Landmark',
                    ),
                  ),
                ],
              );
            },
          ),

          if (_discoveryMode == _DiscoveryMode.all) ...[
            const SizedBox(height: 14),

            const Text(
              'Browse eligible properties '
              'throughout Oroquieta City.',
              style: TextStyle(
                color: AppColors.sage,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modeButton({
    required _DiscoveryMode mode,
    required IconData icon,
    required String label,
  }) {
    final selected = _discoveryMode == mode;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.gold : AppColors.elevated,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            _changeDiscoveryMode(mode);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Column(
              children: [
                Icon(
                  icon,
                  size: 23,
                  color: selected ? AppColors.background : AppColors.gold,
                ),

                const SizedBox(height: 9),

                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected
                        ? AppColors.background
                        : AppColors.champagne,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // LOCATION SEARCH PANELS
  // ==========================================

  Widget _buildLocationPanel({
    required PropertySearchOrigin? origin,
    required int? propertyCount,
  }) {
    if (widget.favoritesOnly || _discoveryMode == _DiscoveryMode.all) {
      return const SizedBox.shrink();
    }

    if (_discoveryMode == _DiscoveryMode.currentLocation) {
      final result = _locationController.result;

      final hasLocation = origin != null;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NearbySearchPanel(
            enabled: true,
            hasLocation: hasLocation,
            radius: _radius,
            loading: _locationController.isLoading,
            propertyCount: propertyCount,
            locationLabel: 'Current location',
            errorMessage: !hasLocation && !_locationController.isLoading
                ? result.message
                : null,
            onEnabledChanged: (enabled) {
              if (!enabled) {
                _changeDiscoveryMode(_DiscoveryMode.all);
              }
            },
            onRadiusChanged: _changeRadius,
            onRequestLocation: _requestCurrentLocation,
            onClearLocation: _clearCurrentLocation,
          ),

          if (!hasLocation && !_locationController.isLoading)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () async {
                  final opened = await _locationController.openSettings();

                  if (!mounted || opened) {
                    return;
                  }

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Check your device or browser '
                        'location permissions.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Location settings'),
              ),
            ),
        ],
      );
    }

    return LandmarkPropertySearchPanel(
      landmarks: OroquietaLandmarks.entries,
      selectedLandmark: _selectedLandmark,
      radius: _radius,
      propertyCount: propertyCount,
      onLandmarkChanged: _selectLandmark,
      onRadiusChanged: _changeRadius,
      onClearLandmark: _clearLandmark,
    );
  }

  // ==========================================
  // LIVE FIRESTORE LISTINGS
  // ==========================================

  Widget _buildListings() {
    return StreamBuilder<List<Room>>(
      stream: _roomsStream,
      builder: (context, roomSnapshot) {
        if (roomSnapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load properties.',
            description:
                'Check your connection and '
                'try again.',
            actionLabel: 'Try again',
            onAction: _reload,
          );
        }

        if (!roomSnapshot.hasData) {
          return _buildSkeletons();
        }

        return StreamBuilder<Set<String>>(
          stream: _favoritesStream,
          builder: (context, favoriteSnapshot) {
            if (favoriteSnapshot.hasError) {
              return PremiumEmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'Unable to load saved properties.',
                description:
                    'Your saved collection '
                    'could not be loaded.',
                actionLabel: 'Try again',
                onAction: _reload,
              );
            }

            if (!favoriteSnapshot.hasData) {
              return _buildSkeletons();
            }

            final favorites = favoriteSnapshot.data!;

            final filtered = _filterRooms(roomSnapshot.data!, favorites);

            final origin = _searchOrigin;

            final distances = <String, double>{};

            final List<Room> rooms;

            if (_requiresLocation) {
              if (origin == null) {
                rooms = [];
              } else {
                final nearby = _locationSearchService.findNearOrigin(
                  origin: origin,
                  properties: filtered,
                  radius: _radius,
                  sortOption: _sortOption,
                );

                rooms = nearby.map((item) => item.room).toList();

                for (final item in nearby) {
                  distances[item.room.id] = item.distanceMeters;
                }
              }
            } else {
              rooms = _sortService.sortProperties(
                properties: filtered,
                option: _sortOption,
              );
            }

            return _buildResults(
              rooms: rooms,
              favorites: favorites,
              distances: distances,
              origin: origin,
            );
          },
        );
      },
    );
  }

  // ==========================================
  // FILTERED SEARCH RESULTS
  // ==========================================

  List<PropertyMapItem> _buildMapProperties(List<Room> rooms) {
    return rooms
        .map((room) {
          return RoomMapAdapter.convert(
            id: room.id,
            title: room.title,
            propertyType: room.type,
            location: room.location,
            latitude: room.latitude,
            longitude: room.longitude,
            price: room.price,
            availableSlots: room.slotsAvailable,
            ownerVerified: room.ownerVerified,
            isPublished: room.isPublished,
            isRestricted: room.isRestricted,
            imageUrl: room.imageUrl,
          );
        })
        .where((property) {
          return property.canDisplay;
        })
        .toList();
  }

  Widget _buildResults({
    required List<Room> rooms,
    required Set<String> favorites,
    required Map<String, double> distances,
    required PropertySearchOrigin? origin,
  }) {
    final waitingForLocation = _requiresLocation && origin == null;

    final mapProperties = _buildMapProperties(rooms);

    final originLabel = origin?.isCurrentLocation == true
        ? 'your current location'
        : origin?.label;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_requiresLocation) ...[
          _buildLocationPanel(
            origin: origin,
            propertyCount: origin == null ? null : rooms.length,
          ),

          const SizedBox(height: 18),
        ],

        PropertySortSelector(
          selectedOption: _sortOption,
          hasLocation: origin != null,
          enabled: !waitingForLocation,
          onChanged: (option) {
            setState(() {
              _sortOption = option;
            });
          },
        ),

        const SizedBox(height: 26),

        if (!widget.favoritesOnly &&
            !waitingForLocation &&
            mapProperties.isNotEmpty) ...[
          OpenPropertyMapButton(
            properties: mapProperties,
            onViewProperty: (propertyId) {
              for (final room in rooms) {
                if (room.id == propertyId) {
                  _openDetails(room);
                  return;
                }
              }
            },
          ),

          const SizedBox(height: 20),
        ],

        Text(
          widget.favoritesOnly
              ? 'Your saved properties'
              : origin != null
              ? 'Nearby properties'
              : 'Discover properties',
          style: AppTheme.editorial(fontSize: 30),
        ),

        const SizedBox(height: 8),

        Text(
          waitingForLocation
              ? 'Choose a search location'
              : '${rooms.length} '
                    '${rooms.length == 1 ? 'property' : 'properties'} found',
          style: const TextStyle(color: AppColors.sage, fontSize: 13),
        ),

        if (origin != null) ...[
          const SizedBox(height: 6),

          Text(
            'Within ${_radius.label} '
            'of ${origin.label}',
            style: const TextStyle(color: AppColors.gold, fontSize: 12),
          ),
        ],

        const SizedBox(height: 24),

        if (waitingForLocation)
          PremiumEmptyState(
            icon: Icons.location_searching_rounded,
            title: 'Choose your search location.',
            description:
                'Select an available location '
                'to discover nearby properties.',
            actionLabel: 'Browse all properties',
            onAction: () {
              _changeDiscoveryMode(_DiscoveryMode.all);
            },
          )
        else if (rooms.isEmpty)
          PremiumEmptyState(
            icon: widget.favoritesOnly
                ? Icons.favorite_border
                : Icons.search_off_rounded,
            title: widget.favoritesOnly
                ? 'Your collection awaits.'
                : 'No matching spaces.',
            description: widget.favoritesOnly
                ? 'Save properties you like, '
                      'or adjust your filters.'
                : origin != null
                ? 'Try increasing your radius '
                      'or adjusting your filters.'
                : 'Try adjusting your '
                      'search filters.',
            actionLabel: 'Clear filters',
            onAction: _resetFilters,
          )
        else
          _buildRoomGrid(
            rooms: rooms,
            favorites: favorites,
            distances: distances,
            originLabel: originLabel,
          ),
      ],
    );
  }

  // ==========================================
  // RESPONSIVE PROPERTY GRID
  // ==========================================

  Widget _buildRoomGrid({
    required List<Room> rooms,
    required Set<String> favorites,
    required Map<String, double> distances,
    required String? originLabel,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 1100
            ? 3
            : width >= 650
            ? 2
            : 1;

        const spacing = 20.0;

        final cardWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: rooms.map((room) {
            return SizedBox(
              width: cardWidth,
              child: RoomCard(
                key: ValueKey(room.id),
                room: room,
                isSaved: favorites.contains(room.id),
                distanceMeters: distances[room.id],
                distanceOriginLabel: originLabel,
                onFavorite: () {
                  _toggleFavorite(room.id, favorites.contains(room.id));
                },
                onDetails: () {
                  _openDetails(room);
                },
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ==========================================
  // LOADING SKELETONS
  // ==========================================

  Widget _buildSkeletons() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100
            ? 3
            : constraints.maxWidth >= 650
            ? 2
            : 1;

        const spacing = 20.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: List.generate(columns * 2, (index) {
            return SizedBox(
              width: width,
              child: const PremiumPropertySkeleton(),
            );
          }),
        );
      },
    );
  }
}
