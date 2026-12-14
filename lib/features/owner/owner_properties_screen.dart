import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:vrent/features/media/screens/owner_media_screen.dart';
import 'package:vrent/features/media/widgets/manage_property_media_button.dart';
import 'package:vrent/features/maps/widgets/property_location_verification_panel.dart';
import 'package:vrent/features/maps/services/location_verification_api.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';
import '../../models/app_user.dart';
import '../../models/room.dart';
import '../../repositories/owner_repository.dart';

import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_empty_state.dart';
import '../../shared/widgets/premium_stat_card.dart';

import 'property_form_screen.dart';

class OwnerPropertiesScreen extends StatefulWidget {
  final AppUser user;
  final bool showOverview;

  const OwnerPropertiesScreen({
    super.key,
    required this.user,
    this.showOverview = false,
  });

  @override
  State<OwnerPropertiesScreen> createState() => _OwnerPropertiesScreenState();
}

class _OwnerPropertiesScreenState extends State<OwnerPropertiesScreen> {
  bool _canOpenMedia(Room room) {
    return widget.user.role == UserRole.owner &&
        !widget.user.isSuspended &&
        room.ownerId == widget.user.uid &&
        !room.isRestricted &&
        !_busy.contains(room.id) &&
        !_publicationChecks.contains(room.id);
  }

  Future<void> _openMediaManager(Room room) async {
    if (!mounted || !_canOpenMedia(room)) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => OwnerMediaScreen(user: widget.user, room: room),
      ),
    );
  }

  final _repository = OwnerRepository();

  final _locationApi = LocationVerificationApi();

  final _searchController = TextEditingController();

  final Set<String> _busy = {};

  final Set<String> _publicationChecks = {};

  late Stream<List<Room>> _stream;

  String _search = '';
  String _filter = 'All listings';
  String _sort = 'Name: A to Z';

  bool get _canManage =>
      RBAC.hasPermission(widget.user, Permission.manageProperties);

  @override
  void initState() {
    super.initState();
    _stream = _repository.watchProperties();
  }

  @override
  void dispose() {
    _locationApi.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _reload() {
    setState(() {
      _stream = _repository.watchProperties();
    });
  }

  String _price(double value) {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 0,
    ).format(value);
  }

  Future<void> _openForm([Room? room]) async {
    if (!_canManage) {
      _message('Owner verification required.');
      return;
    }

    int? branchNumber;
    String? mainPropertyId;

    if (room == null) {
      final existing =
          await _repository.watchProperties().first.timeout(
        const Duration(seconds: 15),
      );
      branchNumber = existing.isEmpty ? 1 : existing.length + 1;
      final mainMatches =
          existing.where((item) => !item.isBranch).toList();
      final mainProperty =
          mainMatches.isEmpty ? null : mainMatches.first;
      mainPropertyId = mainProperty?.id;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PropertyFormScreen(
          user: widget.user,
          room: room,
          branchNumber: branchNumber,
          mainPropertyId: mainPropertyId,
        ),
      ),
    );

    if (saved == true) {
      _message(
        room == null
            ? 'Property draft created successfully.'
            : 'Property updated successfully.',
      );
    }
  }

  Future<void> _perform(
    Room room,
    Future<void> Function() action,
    String message,
  ) async {
    if (!_canManage || _busy.contains(room.id)) {
      return;
    }

    setState(() => _busy.add(room.id));

    try {
      await action();
      _message(message);
    } catch (_) {
      _message(
        'Unable to complete the operation. '
        'Check your permissions and connection.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy.remove(room.id));
      }
    }
  }

  Future<bool> _confirm({
    required String title,
    required String description,
    required String action,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          icon: Icon(
            destructive ? Icons.delete_outline : Icons.public_rounded,
            color: destructive ? AppColors.error : AppColors.gold,
            size: 40,
          ),
          title: Text(title, style: AppTheme.editorial(fontSize: 26)),
          content: Text(description, textAlign: TextAlign.center),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: Text(
                action,
                style: TextStyle(
                  color: destructive ? AppColors.error : AppColors.gold,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  Future<void> _publish(Room room) async {
    if (!_canManage ||
        _busy.contains(room.id) ||
        _publicationChecks.contains(room.id) ||
        room.ownerId != widget.user.uid) {
      return;
    }

    final publishing = !room.isPublished;

    if (publishing && room.isRestricted) {
      _message('Restricted properties cannot be published.');
      return;
    }

    setState(() {
      _publicationChecks.add(room.id);
    });

    try {
      if (publishing) {
        final verification = await _locationApi.getStatus(room.id);

        if (!mounted) return;

        if (!verification.verificationEnabled) {
          _message(
            'Location verification is currently unavailable. '
            'Your property will remain a draft.',
          );
          return;
        }

        if (!verification.isVerified) {
          _message('Verify your property location before publishing.');
          return;
        }
      }

      if (!mounted) return;

      final confirmed = await _confirm(
        title: publishing ? 'Publish property?' : 'Unpublish property?',
        description: publishing
            ? '"${room.title}" will become visible to renters.'
            : '"${room.title}" will be hidden from the marketplace.',
        action: publishing ? 'Publish' : 'Unpublish',
      );

      if (!mounted || !confirmed) return;

      await _perform(
        room,
        () => _repository.setPublished(room.id, publishing),
        publishing ? 'Property published.' : 'Property unpublished.',
      );
    } on LocationVerificationException catch (error) {
      _message(error.message);
    } catch (_) {
      _message('Unable to check property publication requirements.');
    } finally {
      if (mounted) {
        setState(() {
          _publicationChecks.remove(room.id);
        });
      }
    }
  }

  Future<void> _delete(Room room) async {
    if (!_canManage) return;

    if (room.isPublished) {
      _message('Unpublish this property first.');
      return;
    }

    if (room.slotsAvailable != room.totalSlots) {
      _message('Properties with occupied spaces cannot be deleted.');
      return;
    }

    final confirmed = await _confirm(
      title: 'Delete property?',
      description:
          'Permanently delete "${room.title}"? '
          'This action cannot be undone.',
      action: 'Delete',
      destructive: true,
    );

    if (!mounted || !confirmed) return;

    await _perform(
      room,
      () => _repository.deleteProperty(room.id),
      'Property deleted.',
    );
  }

  List<Room> _filteredRooms(List<Room> rooms) {
    final query = _search.trim().toLowerCase();

    final result = rooms.where((room) {
      final searchable = [
        room.title,
        room.type,
        room.location,
        room.city,
        room.barangay,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchable.contains(query);

      final matchesFilter =
          _filter == 'All listings' ||
          (_filter == 'Published' && room.isPublished) ||
          (_filter == 'Drafts' && !room.isPublished);

      return matchesSearch && matchesFilter;
    }).toList();

    switch (_sort) {
      case 'Price: Low to High':
        result.sort((a, b) => a.price.compareTo(b.price));
        break;

      case 'Price: High to Low':
        result.sort((a, b) => b.price.compareTo(a.price));
        break;

      default:
        result.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
    }

    return result;
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _search = '';
      _filter = 'All listings';
      _sort = 'Name: A to Z';
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Room>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load properties.',
            description: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: _reload,
          );
        }

        if (!snapshot.hasData) {
          return const PremiumLoading(
            message: 'Preparing your property portfolio...',
          );
        }

        final rooms = snapshot.data!;
        final filtered = _filteredRooms(rooms);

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
                      _header(wide, rooms.length),

                      const SizedBox(height: 24),

                      if (!_canManage) ...[
                        _verificationNotice(),
                        const SizedBox(height: 24),
                      ],

                      _statistics(rooms),

                      const SizedBox(height: 28),

                      _searchBar(),

                      const SizedBox(height: 16),

                      _filters(),

                      const SizedBox(height: 24),

                      Text(
                        '${filtered.length} '
                        '${filtered.length == 1 ? 'property' : 'properties'}',
                        style: const TextStyle(
                          color: AppColors.sage,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 18),

                      if (rooms.isEmpty)
                        PremiumEmptyState(
                          icon: Icons.apartment_outlined,
                          title: 'Your portfolio starts here.',
                          description:
                              'Create your first property '
                              'listing to get started.',
                          actionLabel: 'Add property',
                          onAction: () => _openForm(),
                        )
                      else if (filtered.isEmpty)
                        PremiumEmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No matching properties.',
                          description:
                              'Try changing your search '
                              'or listing filters.',
                          actionLabel: 'Clear filters',
                          onAction: _clearFilters,
                        )
                      else
                        _propertyGrid(filtered),

                      const SizedBox(height: 36),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _header(bool wide, int propertyCount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('PARTNER COLLECTION', style: AppTheme.eyebrow()),

        const SizedBox(height: 12),

        Text(
          widget.showOverview
              ? 'Welcome, ${widget.user.fullName}.'
              : 'Your properties.',
          style: AppTheme.editorial(fontSize: wide ? 48 : 36),
        ),

        const SizedBox(height: 12),

        const Text(
          'Manage, update and monitor your property portfolio.',
          style: TextStyle(color: AppColors.sage, height: 1.6),
        ),

        const SizedBox(height: 22),

        PremiumButton(
          label: propertyCount == 0
              ? 'Add new property'
              : 'Add branch property',
          icon: Icons.add_rounded,
          onPressed: () => _openForm(),
        ),
      ],
    );
  }

  Widget _verificationNotice() {
    return GlassPanel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.warning, size: 30),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Property management restricted',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 8),

                Text(
                  widget.user.isSuspended
                      ? 'Your account is restricted.'
                      : 'Owner verification is required '
                            'before managing properties.',
                  style: const TextStyle(color: AppColors.sage, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statistics(List<Room> rooms) {
    final published = rooms.where((room) => room.isPublished).length;

    final items = [
      PremiumStatCard(
        title: 'Properties',
        value: '${rooms.length}',
        icon: Icons.apartment_outlined,
      ),
      PremiumStatCard(
        title: 'Published',
        value: '$published',
        icon: Icons.public_rounded,
        accent: AppColors.success,
      ),
      PremiumStatCard(
        title: 'Drafts',
        value: '${rooms.length - published}',
        icon: Icons.edit_note_rounded,
        accent: AppColors.warning,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 3 : 2;

        const spacing = 12.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(width: width, child: item);
          }).toList(),
        );
      },
    );
  }

  Widget _searchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _search = value);
      },
      decoration: InputDecoration(
        hintText: 'Search your properties...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _search.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();

                  setState(() => _search = '');
                },
                icon: const Icon(Icons.close),
              ),
      ),
    );
  }

  Widget _filters() {
    const filters = ['All listings', 'Published', 'Drafts'];

    const sorts = ['Name: A to Z', 'Price: Low to High', 'Price: High to Low'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: filters.map((filter) {
            final selected = _filter == filter;

            return ChoiceChip(
              label: Text(filter),
              selected: selected,
              selectedColor: AppColors.gold,
              labelStyle: TextStyle(
                color: selected ? AppColors.background : AppColors.ivory,
                fontWeight: FontWeight.w700,
              ),
              onSelected: (_) {
                setState(() => _filter = filter);
              },
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        DropdownButtonFormField<String>(
          key: ValueKey(_sort),
          initialValue: _sort,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Sort properties',
            prefixIcon: Icon(Icons.sort_rounded),
          ),
          items: sorts.map((sort) {
            return DropdownMenuItem(value: sort, child: Text(sort));
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _sort = value);
            }
          },
        ),
      ],
    );
  }

  Widget _propertyGrid(List<Room> rooms) {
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
          children: rooms.map((room) {
            return SizedBox(
              key: ValueKey(room.id),
              width: width,
              child: _propertyCard(room),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _propertyCard(Room room) {
    final busy =
        _busy.contains(room.id) || _publicationChecks.contains(room.id);

    final enabled = _canManage && !busy;

    final canVerifyLocation =
        _canManage &&
        widget.user.role == UserRole.owner &&
        widget.user.isVerified &&
        !widget.user.isSuspended &&
        room.ownerId == widget.user.uid &&
        !room.isRestricted;

    final occupied = room.totalSlots > 0
        ? (room.totalSlots - room.slotsAvailable)
              .clamp(0, room.totalSlots)
              .toInt()
        : 0;

    final ratio = room.totalSlots == 0 ? 0.0 : occupied / room.totalSlots;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.65,
            child: Stack(
              fit: StackFit.expand,
              children: [
                room.imageUrl.isEmpty
                    ? _imagePlaceholder()
                    : CachedNetworkImage(
                        imageUrl: room.imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, _) {
                          return const PremiumSkeleton(height: 200, radius: 0);
                        },
                        errorWidget: (_, _, _) {
                          return _imagePlaceholder();
                        },
                      ),

                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x66000000),
                        Colors.transparent,
                        Color(0xAA081F19),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  top: 14,
                  left: 14,
                  child: _statusBadge(room.isPublished),
                ),

                Positioned(
                  top: 10,
                  right: 10,
                  child: Material(
                    color: AppColors.background,
                    shape: const CircleBorder(),
                    child: PopupMenuButton<String>(
                      enabled: enabled,
                      icon: const Icon(Icons.more_horiz, color: AppColors.gold),
                      onSelected: (value) {
                        switch (value) {
                          case 'edit':
                            _openForm(room);
                            break;
                          case 'media':
                            _openMediaManager(room);
                            break;
                          case 'publish':
                            _publish(room);
                            break;
                          case 'delete':
                            _delete(room);
                            break;
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit property'),
                        ),

                        PopupMenuItem(
                          value: 'media',
                          enabled: _canOpenMedia(room),
                          child: const Text('Manage media'),
                        ),

                        PopupMenuItem(
                          value: 'publish',
                          child: Text(
                            room.isPublished ? 'Unpublish' : 'Publish',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete property',
                            style: TextStyle(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        room.type.toUpperCase(),
                        style: AppTheme.eyebrow(),
                      ),
                    ),
                    if (room.isBranch)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.elevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          'BRANCH #${room.branchNumber}',
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.elevated,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'MAIN PROPERTY',
                          style: TextStyle(
                            color: AppColors.sage,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 10),

                Text(
                  room.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.editorial(fontSize: 26),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: AppColors.gold,
                    ),

                    const SizedBox(width: 6),

                    Expanded(
                      child: Text(
                        room.location,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.sage,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(
                      _price(room.price),
                      style: AppTheme.editorial(
                        fontSize: 32,
                        color: AppColors.champagne,
                      ),
                    ),

                    const Padding(
                      padding: EdgeInsets.only(bottom: 5),
                      child: Text(
                        '/ month',
                        style: TextStyle(color: AppColors.sage, fontSize: 12),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                const Divider(),

                const SizedBox(height: 12),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Occupancy',
                        style: TextStyle(color: AppColors.sage),
                      ),
                    ),

                    Text(
                      '$occupied / ${room.totalSlots}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.champagne,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    color: AppColors.gold,
                    backgroundColor: AppColors.elevated,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  '${room.slotsAvailable} available spaces',
                  style: const TextStyle(color: AppColors.sage, fontSize: 12),
                ),

                const SizedBox(height: 22),

                PremiumButton(
                  label: 'Edit listing',
                  icon: Icons.edit_outlined,
                  outlined: true,
                  onPressed: enabled ? () => _openForm(room) : null,
                ),

                const SizedBox(height: 10),

                ManagePropertyMediaButton(
                  onPressed: _canOpenMedia(room)
                      ? () => _openMediaManager(room)
                      : null,
                ),

                const SizedBox(height: 18),

                if (canVerifyLocation)
                  PropertyLocationVerificationPanel(
                    key: ValueKey((
                      room.id,
                      room.city,
                      room.barangay,
                      room.location,
                      room.latitude,
                      room.longitude,
                      room.isPublished,
                    )),
                    propertyId: room.id,
                    enabled: true,
                  ),

                if (room.isRestricted) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.30),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.gpp_bad_outlined,
                          color: AppColors.error,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'This property is restricted. '
                            'Location verification and publication '
                            'are unavailable.',
                            style: TextStyle(
                              color: AppColors.error,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 18),

                PremiumButton(
                  label: room.isPublished ? 'Unpublish' : 'Publish listing',
                  icon: room.isPublished
                      ? Icons.visibility_off_outlined
                      : Icons.public_rounded,
                  outlined: room.isPublished,
                  loading: busy,
                  onPressed: enabled && (room.isPublished || !room.isRestricted)
                      ? () => _publish(room)
                      : null,
                ),

                if (busy) ...[
                  const SizedBox(height: 14),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(bool published) {
    final color = published ? AppColors.success : AppColors.warning;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),

          const SizedBox(width: 7),

          Text(
            published ? 'PUBLISHED' : 'DRAFT',
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.emeraldGradient),
      child: const Icon(
        Icons.apartment_outlined,
        color: AppColors.gold,
        size: 64,
      ),
    );
  }
}
