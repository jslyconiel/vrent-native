import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';
import '../../models/app_user.dart';
import '../../models/room.dart';
import '../../repositories/admin_repository.dart';
import '../../services/property_moderation_actions.dart';
import '../media/widgets/property_media_section.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_stat_card.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_empty_state.dart';

class AdminPropertiesScreen extends StatefulWidget {
  final AppUser user;

  const AdminPropertiesScreen({super.key, required this.user});

  @override
  State<AdminPropertiesScreen> createState() => _AdminPropertiesScreenState();
}

class _AdminPropertiesScreenState extends State<AdminPropertiesScreen> {
  final AdminRepository _repository = AdminRepository();

  final PropertyModerationActions _actions = PropertyModerationActions();

  final TextEditingController _searchController = TextEditingController();

  final Set<String> _busy = {};

  late final Stream<List<Room>> _propertiesStream;

  String _filter = 'All properties';

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 0,
  );

  bool get _canModerate =>
      RBAC.hasPermission(widget.user, Permission.moderateProperties);

  @override
  void initState() {
    super.initState();
    _propertiesStream = _repository.watchProperties();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _status(Room room) {
    if (room.isRestricted) {
      return 'Restricted';
    }

    return room.isPublished ? 'Published' : 'Draft';
  }

  Color _statusColor(Room room) {
    if (room.isRestricted) {
      return AppColors.error;
    }

    return room.isPublished ? AppColors.success : AppColors.gold;
  }

  List<Room> _filteredRooms(List<Room> rooms) {
    final query = _searchController.text.trim().toLowerCase();

    return rooms.where((room) {
      final searchable = [
        room.title,
        room.ownerName,
        room.location,
        room.city,
        room.type,
        room.id,
      ].join(' ').toLowerCase();

      final matchesSearch = searchable.contains(query);

      final matchesFilter =
          _filter == 'All properties' ||
          (_filter == 'Published' && room.isPublished && !room.isRestricted) ||
          (_filter == 'Drafts' && !room.isPublished && !room.isRestricted) ||
          (_filter == 'Restricted' && room.isRestricted);

      return matchesSearch && matchesFilter;
    }).toList();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _moderate(Room room) async {
    if (!_canModerate || _busy.contains(room.id)) {
      return;
    }

    final restricted = !room.isRestricted;

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ModerationDialog(room: room, restricted: restricted),
    );

    if (reason == null || !mounted) return;

    setState(() {
      _busy.add(room.id);
    });

    try {
      await _actions.setRestriction(
        roomId: room.id,
        restricted: restricted,
        reason: reason,
      );

      _message(
        restricted
            ? 'Property restricted successfully.'
            : 'Restriction lifted. Property remains unpublished.',
      );
    } catch (error) {
      _message('Moderation failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          _busy.remove(room.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canModerate) {
      return const PremiumEmptyState(
        icon: Icons.lock_outline,
        title: 'Access restricted',
        description: 'You do not have property moderation permission.',
      );
    }

    return StreamBuilder<List<Room>>(
      stream: _propertiesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.error_outline,
            title: 'Unable to load properties',
            description: '${snapshot.error}',
          );
        }

        if (!snapshot.hasData) {
          return const PremiumLoading(message: 'Loading property portfolio...');
        }

        final rooms = snapshot.data!;
        final filtered = _filteredRooms(rooms);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(),
              const SizedBox(height: 24),
              _statistics(rooms),
              const SizedBox(height: 24),
              _securityNotice(),
              const SizedBox(height: 24),
              _searchAndFilters(),
              const SizedBox(height: 24),
              Text(
                '${filtered.length} properties found',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              if (filtered.isEmpty)
                const PremiumEmptyState(
                  icon: Icons.apartment_outlined,
                  title: 'No properties found',
                  description:
                      'Properties matching your filters will appear here.',
                )
              else
                _propertyGrid(filtered),
            ],
          ),
        );
      },
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('VRENT • ADMINISTRATION', style: AppTheme.eyebrow()),
        const SizedBox(height: 10),
        Text('Property Management', style: AppTheme.editorial(fontSize: 34)),
        const SizedBox(height: 8),
        const Text(
          'Monitor listings, enforce platform standards, '
          'and manage property restrictions.',
          style: TextStyle(color: AppColors.muted, height: 1.6),
        ),
      ],
    );
  }

  Widget _statistics(List<Room> rooms) {
    final published = rooms
        .where((room) => room.isPublished && !room.isRestricted)
        .length;

    final drafts = rooms
        .where((room) => !room.isPublished && !room.isRestricted)
        .length;

    final restricted = rooms.where((room) => room.isRestricted).length;

    final cards = [
      PremiumStatCard(
        title: 'Total Properties',
        value: '${rooms.length}',
        icon: Icons.apartment_outlined,
        accent: AppColors.gold,
      ),
      PremiumStatCard(
        title: 'Published',
        value: '$published',
        icon: Icons.check_circle_outline,
        accent: AppColors.success,
      ),
      PremiumStatCard(
        title: 'Drafts',
        value: '$drafts',
        icon: Icons.description_outlined,
        accent: AppColors.champagne,
      ),
      PremiumStatCard(
        title: 'Restricted',
        value: '$restricted',
        icon: Icons.gpp_bad_outlined,
        accent: AppColors.error,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 500
            ? 2
            : 1;

        const spacing = 16.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards.map((card) {
            return SizedBox(width: width, child: card);
          }).toList(),
        );
      },
    );
  }

  Widget _securityNotice() {
    return const GlassPanel(
      goldBorder: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_outlined, color: AppColors.gold, size: 30),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Moderation policy',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'All restriction actions require a reason '
                  'and are recorded in the administrative audit log. '
                  'Restricted properties cannot be republished '
                  'until their restrictions are lifted.',
                  style: TextStyle(color: AppColors.muted, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchAndFilters() {
    const filters = ['All properties', 'Published', 'Drafts', 'Restricted'];

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search property, owner or location...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: filters.map((filter) {
              final selected = _filter == filter;

              return ChoiceChip(
                label: Text(filter),
                selected: selected,
                selectedColor: AppColors.gold,
                backgroundColor: AppColors.surface,
                labelStyle: TextStyle(
                  color: selected ? AppColors.background : AppColors.ivory,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) {
                  setState(() {
                    _filter = filter;
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _propertyGrid(List<Room> rooms) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1200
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
            return SizedBox(width: width, child: _propertyCard(room));
          }).toList(),
        );
      },
    );
  }

  Widget _propertyCard(Room room) {
    final color = _statusColor(room);
    final busy = _busy.contains(room.id);

    return GlassPanel(
      padding: EdgeInsets.zero,
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _propertyImage(room),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: color.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    _status(room).toUpperCase(),
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(room.title, style: AppTheme.editorial(fontSize: 23)),
                const SizedBox(height: 12),
                _information(Icons.person_outline, room.ownerName),
                const SizedBox(height: 8),
                _information(Icons.location_on_outlined, room.location),
                const SizedBox(height: 8),
                _information(Icons.meeting_room_outlined, room.type),
                const SizedBox(height: 16),
                Text(
                  '${_currency.format(room.price)} / month',
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${room.slotsAvailable} of '
                  '${room.totalSlots} slots available',
                  style: const TextStyle(color: AppColors.muted),
                ),
                if (room.isRestricted) ...[
                  const SizedBox(height: 16),
                  _restrictionNotice(room),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: PremiumButton(
                    label: 'View details',
                    icon: Icons.visibility_outlined,
                    outlined: true,
                    onPressed: () => _showDetails(room),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: PremiumButton(
                    label: room.isRestricted
                        ? 'Lift restriction'
                        : 'Restrict property',
                    icon: room.isRestricted
                        ? Icons.lock_open
                        : Icons.gpp_bad_outlined,
                    loading: busy,
                    onPressed: busy ? null : () => _moderate(room),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _propertyImage(Room room) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SizedBox(
        width: double.infinity,
        height: 190,
        child: room.imageUrl.isEmpty
            ? _imagePlaceholder()
            : CachedNetworkImage(
                imageUrl: room.imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, _) => _imagePlaceholder(),
                errorWidget: (_, _, _) => _imagePlaceholder(),
              ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: AppColors.elevated,
      alignment: Alignment.center,
      child: const Icon(
        Icons.apartment_outlined,
        size: 65,
        color: AppColors.gold,
      ),
    );
  }

  Widget _information(IconData icon, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value.isEmpty ? 'Not specified' : value,
            style: const TextStyle(color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _restrictionNotice(Room room) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: AppColors.error,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Restriction reason',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            room.moderationReason.isEmpty
                ? 'No reason recorded.'
                : room.moderationReason,
            style: const TextStyle(color: AppColors.ivory, height: 1.5),
          ),
        ],
      ),
    );
  }

  void _showDetails(Room room) {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(room.title, style: AppTheme.editorial(fontSize: 25)),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _information(Icons.fingerprint, 'Property ID: ${room.id}'),
                  const SizedBox(height: 12),
                  _information(
                    Icons.person_outline,
                    'Owner: ${room.ownerName}',
                  ),
                  const SizedBox(height: 12),
                  _information(
                    Icons.badge_outlined,
                    'Owner ID: ${room.ownerId}',
                  ),
                  const SizedBox(height: 12),
                  _information(Icons.location_on_outlined, room.location),
                  const SizedBox(height: 12),
                  _information(Icons.info_outline, 'Status: ${_status(room)}'),
                  const SizedBox(height: 20),
                  const Text(
                    'Description',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    room.description.isEmpty
                        ? 'No description provided.'
                        : room.description,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Property media',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  PropertyMediaSection(
                    propertyId: room.id,
                    fallbackImageUrl: room.imageUrl,
                    galleryHeight: 220,
                  ),
                  if (room.isRestricted) ...[
                    const SizedBox(height: 20),
                    _restrictionNotice(room),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}

class _ModerationDialog extends StatefulWidget {
  final Room room;
  final bool restricted;

  const _ModerationDialog({required this.room, required this.restricted});

  @override
  State<_ModerationDialog> createState() => _ModerationDialogState();
}

class _ModerationDialogState extends State<_ModerationDialog> {
  final _formKey = GlobalKey<FormState>();

  final _reasonController = TextEditingController();

  bool _confirmed = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_confirmed) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    Navigator.pop(context, _reasonController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final restricting = widget.restricted;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        restricting ? 'Restrict property' : 'Lift property restriction',
        style: AppTheme.editorial(fontSize: 25),
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.room.title,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  restricting
                      ? 'This property will be unpublished '
                            'and prevented from being republished.'
                      : 'The owner will regain publishing '
                            'permission. The property will remain '
                            'unpublished until the owner publishes it.',
                  style: const TextStyle(color: AppColors.muted, height: 1.5),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _reasonController,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Reason for this action',
                    hintText: 'Enter a clear explanation...',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    final reason = value?.trim() ?? '';

                    if (reason.length < 5) {
                      return 'Enter at least 5 characters.';
                    }

                    if (reason.length > 500) {
                      return 'Maximum 500 characters.';
                    }

                    return null;
                  },
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _confirmed,
                  activeColor: AppColors.gold,
                  title: const Text(
                    'I confirm this administrative action.',
                    style: TextStyle(fontSize: 13),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _confirmed = value ?? false;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _confirmed ? _submit : null,
          style: FilledButton.styleFrom(
            backgroundColor: restricting ? AppColors.error : AppColors.gold,
            foregroundColor: AppColors.background,
          ),
          child: Text(restricting ? 'Confirm restriction' : 'Lift restriction'),
        ),
      ],
    );
  }
}
