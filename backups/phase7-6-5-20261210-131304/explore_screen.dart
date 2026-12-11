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

import 'room_details_screen.dart';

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

  late Stream<List<Room>> _roomsStream;
  late Stream<Set<String>> _favoritesStream;

  final Set<String> _saving = {};

  String _search = '';
  String _type = 'All';
  String _sort = 'Recommended';

  double _budget = 15000;

  bool _availableOnly = false;
  bool _verifiedOnly = false;
  bool _showFilters = false;

  static const _types = [
    'All',
    'Private Room',
    'Studio',
    'Dormitory Bed',
    'Shared Room',
  ];

  static const _sortOptions = [
    'Recommended',
    'Price: Low to High',
    'Price: High to Low',
    'Name: A to Z',
  ];

  @override
  void initState() {
    super.initState();

    _roomsStream = _repository.watchPublishedRooms();

    _favoritesStream = _repository.watchFavorites(widget.user.uid);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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

  List<Room> _filterRooms(List<Room> rooms, Set<String> favorites) {
    final query = _search.trim().toLowerCase();

    final filtered = rooms.where((room) {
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

      final matchesType = _type == 'All' || room.type == _type;

      final matchesBudget = _budget >= 15000 || room.price <= _budget;

      final matchesAvailability = !_availableOnly || room.slotsAvailable > 0;

      final matchesVerification = !_verifiedOnly || room.ownerVerified;

      return matchesSearch &&
          matchesType &&
          matchesBudget &&
          matchesAvailability &&
          matchesVerification;
    }).toList();

    switch (_sort) {
      case 'Price: Low to High':
        filtered.sort((a, b) => a.price.compareTo(b.price));
        break;

      case 'Price: High to Low':
        filtered.sort((a, b) => b.price.compareTo(a.price));
        break;

      case 'Name: A to Z':
        filtered.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;

      default:
        filtered.sort((a, b) {
          final availableComparison = (b.slotsAvailable > 0 ? 1 : 0).compareTo(
            a.slotsAvailable > 0 ? 1 : 0,
          );

          if (availableComparison != 0) {
            return availableComparison;
          }

          final verifiedComparison = (b.ownerVerified ? 1 : 0).compareTo(
            a.ownerVerified ? 1 : 0,
          );

          if (verifiedComparison != 0) {
            return verifiedComparison;
          }

          return a.title.compareTo(b.title);
        });
    }

    return filtered;
  }

  void _resetFilters() {
    _searchController.clear();

    setState(() {
      _search = '';
      _type = 'All';
      _budget = 15000;
      _availableOnly = false;
      _verifiedOnly = false;
      _sort = 'Recommended';
    });
  }

  void _reload() {
    setState(() {
      _roomsStream = _repository.watchPublishedRooms();

      _favoritesStream = _repository.watchFavorites(widget.user.uid);
    });
  }

  Future<void> _toggleFavorite(String roomId, bool isSaved) async {
    if (_saving.contains(roomId)) return;

    _saving.add(roomId);

    try {
      await _repository.toggleFavorite(
        uid: widget.user.uid,
        roomId: roomId,
        isSaved: isSaved,
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update saved properties.')),
      );
    } finally {
      _saving.remove(roomId);
    }
  }

  void _openDetails(Room room) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) {
          return RoomDetailsScreen(room: room);
        },
      ),
    );
  }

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

                  const SizedBox(height: 28),

                  _buildListings(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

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
              ? 'Revisit the places that caught your attention.'
              : 'Discover a place that feels like home.',
          style: const TextStyle(
            color: AppColors.sage,
            fontSize: 14,
            height: 1.6,
          ),
        ),
      ],
    );
  }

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
                    'Thoughtful spaces for everyday living.',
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

                        setState(() => _search = '');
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
                setState(() => _type = type);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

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
              setState(() => _budget = value);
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
                setState(() => _availableOnly = value);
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
                setState(() => _verifiedOnly = value);
              },
            ),
          ),

          const SizedBox(height: 16),

          DropdownButtonFormField<String>(
            initialValue: _sort,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Sort properties',
              prefixIcon: Icon(Icons.sort_rounded),
            ),
            items: _sortOptions.map((option) {
              return DropdownMenuItem(value: option, child: Text(option));
            }).toList(),
            onChanged: (value) {
              if (value == null) return;

              setState(() => _sort = value);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildListings() {
    return StreamBuilder<List<Room>>(
      stream: _roomsStream,
      builder: (context, roomSnapshot) {
        if (roomSnapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load properties.',
            description: 'Check your connection and try again.',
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
                description: 'Your saved collection could not be loaded.',
                actionLabel: 'Try again',
                onAction: _reload,
              );
            }

            if (!favoriteSnapshot.hasData) {
              return _buildSkeletons();
            }

            final favorites = favoriteSnapshot.data!;

            final rooms = _filterRooms(roomSnapshot.data!, favorites);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.favoritesOnly
                      ? 'Your saved properties'
                      : 'Discover properties',
                  style: AppTheme.editorial(fontSize: 30),
                ),

                const SizedBox(height: 8),

                Text(
                  '${rooms.length} '
                  '${rooms.length == 1 ? 'property' : 'properties'} found',
                  style: const TextStyle(color: AppColors.sage, fontSize: 13),
                ),

                const SizedBox(height: 24),

                if (rooms.isEmpty)
                  PremiumEmptyState(
                    icon: widget.favoritesOnly
                        ? Icons.favorite_border
                        : Icons.search_off_rounded,
                    title: widget.favoritesOnly
                        ? 'Your collection awaits.'
                        : 'No matching spaces.',
                    description: widget.favoritesOnly
                        ? 'Save properties you like, or adjust your filters.'
                        : 'Try adjusting your search filters.',
                    actionLabel: 'Clear filters',
                    onAction: _resetFilters,
                  )
                else
                  _buildRoomGrid(rooms, favorites),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildRoomGrid(List<Room> rooms, Set<String> favorites) {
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
