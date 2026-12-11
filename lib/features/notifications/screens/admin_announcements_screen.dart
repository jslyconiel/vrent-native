import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../config/notification_config.dart';
import '../models/app_announcement.dart';
import '../models/announcement_types.dart';
import '../repositories/announcement_repository.dart';

class AdminAnnouncementsScreen extends StatefulWidget {
  final String currentUserId;
  final String role;
  final bool isSuspended;

  final Future<void> Function()? onCreateAnnouncement;

  final Future<void> Function(AppAnnouncement)? onEditAnnouncement;

  const AdminAnnouncementsScreen({
    super.key,
    required this.currentUserId,
    required this.role,
    this.isSuspended = false,
    this.onCreateAnnouncement,
    this.onEditAnnouncement,
  });

  @override
  State<AdminAnnouncementsScreen> createState() =>
      _AdminAnnouncementsScreenState();
}

class _AdminAnnouncementsScreenState extends State<AdminAnnouncementsScreen> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);
  static const _danger = Color(0xFFE57373);
  static const _success = Color(0xFF55C995);

  final _repository = AnnouncementRepository();

  final Set<String> _busy = {};

  AnnouncementStatus? _filter;

  Stream<List<AppAnnouncement>>? _stream;

  bool get _eligible =>
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      ['admin', 'superAdmin'].contains(widget.role) &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _enabled =>
      _eligible &&
      NotificationConfig.enabled &&
      NotificationConfig.systemAnnouncementsEnabled;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant AdminAnnouncementsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.role != widget.role ||
        oldWidget.isSuspended != widget.isSuspended) {
      _busy.clear();
      _connect();
    }
  }

  void _connect() {
    _stream = _enabled
        ? _repository.watchMyAnnouncements(
            authorRole: widget.role,
            status: _filter,
            limit: 100,
          )
        : null;
  }

  void _refresh() {
    setState(_connect);
  }

  void _changeFilter(AnnouncementStatus? status) {
    setState(() {
      _filter = status;
      _connect();
    });
  }

  bool _ownsAnnouncement(AppAnnouncement item) {
    return item.authorId == widget.currentUserId &&
        item.authorRole == widget.role &&
        item.isSystemAnnouncement;
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Color _statusColor(AnnouncementStatus status) {
    switch (status) {
      case AnnouncementStatus.published:
        return _success;
      case AnnouncementStatus.archived:
        return _sage;
      default:
        return _gold;
    }
  }

  Color _priorityColor(AnnouncementPriority priority) {
    switch (priority) {
      case AnnouncementPriority.urgent:
        return _danger;
      case AnnouncementPriority.important:
        return const Color(0xFFE6B85C);
      default:
        return _sage;
    }
  }

  String _audienceLabel(AnnouncementAudience audience) {
    switch (audience) {
      case AnnouncementAudience.allRenters:
        return 'All renters';
      case AnnouncementAudience.allOwners:
        return 'All owners';
      case AnnouncementAudience.allUsers:
        return 'All VRent users';
      default:
        return 'Unavailable audience';
    }
  }

  String _date(DateTime? value) {
    if (value == null) return 'Not available';

    return DateFormat('MMM d, yyyy - h:mm a').format(value.toLocal());
  }

  Future<void> _archive(AppAnnouncement item) async {
    if (!_enabled ||
        !_ownsAnnouncement(item) ||
        _busy.contains(item.id) ||
        item.status == AnnouncementStatus.archived) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _forest,
        title: const Text(
          'Archive announcement?',
          style: TextStyle(color: _ivory),
        ),
        content: const Text(
          'Archived announcements will no longer '
          'be available to their audience.',
          style: TextStyle(color: _sage),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Archive', style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );

    if (!mounted ||
        confirmed != true ||
        !_enabled ||
        !_ownsAnnouncement(item) ||
        _busy.contains(item.id)) {
      return;
    }

    setState(() => _busy.add(item.id));

    try {
      await _repository.archiveAnnouncement(item.id);

      if (_enabled && _ownsAnnouncement(item)) {
        _message('Announcement archived.');
      }
    } catch (_) {
      _message('Unable to archive announcement.');
    } finally {
      if (mounted) {
        setState(() => _busy.remove(item.id));
      }
    }
  }

  Future<void> _view(AppAnnouncement item) async {
    if (!_enabled || !_ownsAnnouncement(item)) return;

    try {
      final current = await _repository.getAnnouncement(item.id);

      if (!mounted ||
          !_enabled ||
          current == null ||
          !_ownsAnnouncement(current)) {
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _forest,
        isScrollControlled: true,
        builder: (sheetContext) {
          return SafeArea(
            child: FractionallySizedBox(
              heightFactor: 0.75,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text(
                    'SYSTEM ANNOUNCEMENT',
                    style: TextStyle(
                      color: _gold,
                      fontSize: 11,
                      letterSpacing: 2,
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    current.title,
                    style: const TextStyle(
                      color: _ivory,
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    _audienceLabel(current.audience),
                    style: const TextStyle(color: _gold),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Created: ${_date(current.createdAt)}',
                    style: const TextStyle(color: _sage),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Expiration: ${current.expiresAt == null ? "None" : _date(current.expiresAt)}',
                    style: const TextStyle(color: _sage),
                  ),

                  const SizedBox(height: 24),

                  SelectableText(
                    current.body,
                    style: const TextStyle(
                      color: _ivory,
                      height: 1.7,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (_) {
      _message('Unable to open announcement.');
    }
  }

  Widget _tag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _filterChip(String label, AnnouncementStatus? status) {
    final selected = _filter == status;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: _gold,
      backgroundColor: _forest,
      side: const BorderSide(color: _border),
      labelStyle: TextStyle(color: selected ? _midnight : _ivory),
      onSelected: (_) => _changeFilter(status),
    );
  }

  Widget _announcementCard(AppAnnouncement item) {
    final isDraft = item.status == AnnouncementStatus.draft;

    final isArchived = item.status == AnnouncementStatus.archived;

    final busy = _busy.contains(item.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _tag(item.status.label, _statusColor(item.status)),

              _tag(item.priority.label, _priorityColor(item.priority)),

              if (item.isExpiredAt(DateTime.now())) _tag('Expired', _danger),
            ],
          ),

          const SizedBox(height: 16),

          Text(
            item.title,
            style: const TextStyle(
              color: _ivory,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              const Icon(Icons.groups_outlined, color: _gold, size: 18),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  _audienceLabel(item.audience),
                  style: const TextStyle(color: _gold, fontSize: 12),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            item.body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _sage, height: 1.6),
          ),

          const SizedBox(height: 14),

          Text(
            'Updated ${_date(item.updatedAt)}',
            style: const TextStyle(color: _sage, fontSize: 11),
          ),

          const Divider(height: 26, color: _border),

          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: busy ? null : () => _view(item),
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const Text('View'),
                style: TextButton.styleFrom(foregroundColor: _gold),
              ),

              if (isDraft)
                TextButton.icon(
                  onPressed: busy || widget.onEditAnnouncement == null
                      ? null
                      : () => widget.onEditAnnouncement!(item),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(foregroundColor: _gold),
                ),

              if (!isArchived)
                TextButton.icon(
                  onPressed: busy ? null : () => _archive(item),
                  icon: const Icon(Icons.archive_outlined, size: 17),
                  label: Text(busy ? 'Archiving...' : 'Archive'),
                  style: TextButton.styleFrom(foregroundColor: _danger),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _empty({
    required IconData icon,
    required String title,
    required String message,
    bool retry = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _gold, size: 54),

            const SizedBox(height: 18),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ivory,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _sage, height: 1.6),
            ),

            if (retry) ...[
              const SizedBox(height: 18),

              OutlinedButton(
                onPressed: _refresh,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.role == 'superAdmin'
                ? 'SUPER ADMINISTRATION'
                : 'ADMINISTRATION',
            style: const TextStyle(
              color: _gold,
              fontSize: 11,
              letterSpacing: 2,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'System announcements.',
            style: TextStyle(
              color: _ivory,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Manage official notices and updates '
            'for the VRent community in Oroquieta City.',
            style: TextStyle(color: _sage, fontSize: 13, height: 1.6),
          ),

          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _elevated,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.admin_panel_settings_outlined, color: _gold),

                SizedBox(width: 12),

                Expanded(
                  child: Text(
                    'Official platform announcements. '
                    'Publication requires secure '
                    'administrator authorization.',
                    style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filterChip('All', null),

              _filterChip('Drafts', AnnouncementStatus.draft),

              _filterChip('Published', AnnouncementStatus.published),

              _filterChip('Archived', AnnouncementStatus.archived),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (!_eligible) {
      return _empty(
        icon: Icons.lock_outline,
        title: 'Access restricted',
        message: 'An authorized administrator account is required.',
      );
    }

    if (!_enabled) {
      return _empty(
        icon: Icons.campaign_outlined,
        title: 'System announcements',
        message: 'This feature is currently under preparation.',
      );
    }

    return Column(
      children: [
        _header(),

        Expanded(
          child: StreamBuilder<List<AppAnnouncement>>(
            key: ValueKey(
              '${widget.currentUserId}-${widget.role}-${_filter?.name}',
            ),
            stream: _stream,
            builder: (context, snapshot) {
              if (!_enabled) {
                return const SizedBox.shrink();
              }

              if (snapshot.hasError) {
                return _empty(
                  icon: Icons.cloud_off_outlined,
                  title: 'Unable to load announcements',
                  message: 'Check your connection and permissions.',
                  retry: true,
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: _gold),
                );
              }

              final items = (snapshot.data ?? <AppAnnouncement>[])
                  .where((item) => item.isValid && _ownsAnnouncement(item))
                  .toList();

              if (items.isEmpty) {
                return _empty(
                  icon: Icons.campaign_outlined,
                  title: 'No announcements yet',
                  message:
                      'Create an official announcement '
                      'to keep the VRent community informed.',
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                itemCount: items.length,
                itemBuilder: (_, index) => _announcementCard(items[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _midnight,

      appBar: AppBar(
        backgroundColor: _midnight,
        foregroundColor: _ivory,
        title: const Text('Announcements'),
        actions: [
          if (_enabled)
            IconButton(
              tooltip: 'Refresh',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),

      body: SafeArea(child: _body()),

      floatingActionButton: _enabled && widget.onCreateAnnouncement != null
          ? FloatingActionButton.extended(
              onPressed: () => widget.onCreateAnnouncement!(),
              backgroundColor: _gold,
              foregroundColor: _midnight,
              icon: const Icon(Icons.add),
              label: const Text('New announcement'),
            )
          : null,
    );
  }
}
