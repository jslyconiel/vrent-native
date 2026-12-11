import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../config/notification_config.dart';
import '../models/app_announcement.dart';
import '../models/announcement_types.dart';
import '../repositories/announcement_repository.dart';

class OwnerAnnouncementsScreen extends StatefulWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;

  final Future<void> Function(AppAnnouncement)? onEditAnnouncement;

  final Future<void> Function()? onCreateAnnouncement;

  const OwnerAnnouncementsScreen({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
    this.onEditAnnouncement,
    this.onCreateAnnouncement,
  });

  @override
  State<OwnerAnnouncementsScreen> createState() =>
      _OwnerAnnouncementsScreenState();
}

class _OwnerAnnouncementsScreenState extends State<OwnerAnnouncementsScreen> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);
  static const _success = Color(0xFF55C995);
  static const _warning = Color(0xFFE6B85C);
  static const _danger = Color(0xFFE57373);

  final _repository = AnnouncementRepository();

  Stream<List<AppAnnouncement>>? _announcements;

  AnnouncementStatus? _filter;

  final Set<String> _archiving = {};

  bool _creating = false;

  bool get _eligible =>
      widget.isVerified &&
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _enabled =>
      _eligible &&
      NotificationConfig.enabled &&
      NotificationConfig.ownerAnnouncementsEnabled;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant OwnerAnnouncementsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId ||
        oldWidget.isVerified != widget.isVerified ||
        oldWidget.isSuspended != widget.isSuspended) {
      _filter = null;
      _archiving.clear();
      _connect();
    }
  }

  void _connect() {
    _announcements = _enabled
        ? _repository.watchMyAnnouncements(
            authorRole: 'owner',
            status: _filter,
            limit: 100,
          )
        : null;
  }

  void _changeFilter(AnnouncementStatus? status) {
    if (_filter == status) return;

    setState(() {
      _filter = status;
      _connect();
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createAnnouncement() async {
    final callback = widget.onCreateAnnouncement;

    if (!_enabled || _creating || callback == null) {
      return;
    }

    setState(() => _creating = true);

    try {
      await callback();
    } catch (_) {
      _showMessage('Unable to open announcement editor.');
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  Future<void> _editAnnouncement(AppAnnouncement item) async {
    final callback = widget.onEditAnnouncement;

    if (!_enabled ||
        callback == null ||
        !item.belongsToAuthor(widget.currentUserId) ||
        item.status != AnnouncementStatus.draft) {
      return;
    }

    try {
      await callback(item);
    } catch (_) {
      _showMessage('Unable to edit announcement.');
    }
  }

  Future<void> _archiveAnnouncement(AppAnnouncement item) async {
    if (!_enabled ||
        !item.belongsToAuthor(widget.currentUserId) ||
        item.status == AnnouncementStatus.archived ||
        _archiving.contains(item.id)) {
      return;
    }

    final uid = widget.currentUserId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _forest,
          title: const Text(
            'Archive announcement?',
            style: TextStyle(color: _ivory),
          ),
          content: const Text(
            'Tenants will no longer be able to view '
            'this announcement through VRent.',
            style: TextStyle(color: _sage),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(foregroundColor: _danger),
              child: const Text('Archive'),
            ),
          ],
        );
      },
    );

    if (!mounted ||
        confirmed != true ||
        !_enabled ||
        widget.currentUserId != uid) {
      return;
    }

    setState(() => _archiving.add(item.id));

    try {
      await _repository.archiveAnnouncement(item.id);

      if (mounted && widget.currentUserId == uid) {
        _showMessage('Announcement archived.');
      }
    } catch (_) {
      if (mounted && widget.currentUserId == uid) {
        _showMessage('Unable to archive announcement.');
      }
    } finally {
      if (mounted) {
        setState(() => _archiving.remove(item.id));
      }
    }
  }

  Color _statusColor(AppAnnouncement item) {
    switch (item.status) {
      case AnnouncementStatus.published:
        return _success;

      case AnnouncementStatus.draft:
        return _warning;

      case AnnouncementStatus.archived:
      case AnnouncementStatus.unknown:
        return _sage;
    }
  }

  Color _priorityColor(AnnouncementPriority priority) {
    switch (priority) {
      case AnnouncementPriority.urgent:
        return _danger;

      case AnnouncementPriority.important:
        return _warning;

      default:
        return _gold;
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Not available';

    return DateFormat('MMM d, yyyy - h:mm a').format(date.toLocal());
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _announcementCard(AppAnnouncement item) {
    final isDraft = item.status == AnnouncementStatus.draft;

    final isArchived = item.status == AnnouncementStatus.archived;

    final isBusy = _archiving.contains(item.id);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _elevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.campaign_outlined, color: _gold),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  item.propertyTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _sage,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _statusBadge(item.status.label, _statusColor(item)),

              _statusBadge(item.priority.label, _priorityColor(item.priority)),

              if (item.expiresAt != null &&
                  item.expiresAt!.isBefore(DateTime.now()))
                _statusBadge('Expired', _danger),
            ],
          ),

          const SizedBox(height: 14),

          Text(
            item.title,
            style: const TextStyle(
              color: _ivory,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            item.body,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _sage, fontSize: 13, height: 1.6),
          ),

          const SizedBox(height: 16),

          const Row(
            children: [
              Icon(Icons.groups_outlined, color: _gold, size: 17),
              SizedBox(width: 7),
              Text(
                'Property tenants only',
                style: TextStyle(color: _sage, fontSize: 11),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            'Updated: ${_formatDate(item.updatedAt)}',
            style: const TextStyle(color: _sage, fontSize: 11),
          ),

          if (item.expiresAt != null) ...[
            const SizedBox(height: 5),
            Text(
              'Expires: ${_formatDate(item.expiresAt)}',
              style: const TextStyle(color: _sage, fontSize: 11),
            ),
          ],

          const SizedBox(height: 16),

          const Divider(color: _border),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _viewAnnouncement(item),
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const Text('View'),
                style: TextButton.styleFrom(foregroundColor: _gold),
              ),

              if (isDraft)
                TextButton.icon(
                  onPressed: widget.onEditAnnouncement == null
                      ? null
                      : () => _editAnnouncement(item),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(foregroundColor: _gold),
                ),

              if (!isArchived)
                TextButton.icon(
                  onPressed: isBusy ? null : () => _archiveAnnouncement(item),
                  icon: const Icon(Icons.archive_outlined, size: 17),
                  label: Text(isBusy ? 'Archiving...' : 'Archive'),
                  style: TextButton.styleFrom(foregroundColor: _danger),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _viewAnnouncement(AppAnnouncement item) async {
    if (!_enabled) return;

    final uid = widget.currentUserId;

    try {
      final latest = await _repository.getAnnouncement(item.id);

      if (!mounted ||
          !_enabled ||
          widget.currentUserId != uid ||
          latest == null ||
          !latest.belongsToAuthor(uid)) {
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _forest,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    latest.propertyTitle,
                    style: const TextStyle(color: _gold, fontSize: 12),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    latest.title,
                    style: const TextStyle(
                      color: _ivory,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 18),

                  SelectableText(
                    latest.body,
                    style: const TextStyle(
                      color: _sage,
                      fontSize: 14,
                      height: 1.7,
                    ),
                  ),

                  const SizedBox(height: 24),

                  OutlinedButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: OutlinedButton.styleFrom(foregroundColor: _gold),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (_) {
      _showMessage('Announcement unavailable.');
    }
  }

  Widget _filterChip(String label, AnnouncementStatus? status) {
    final selected = _filter == status;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => _changeFilter(status),
      showCheckmark: false,
      selectedColor: _gold,
      backgroundColor: _forest,
      side: BorderSide(color: selected ? _gold : _border),
      labelStyle: TextStyle(
        color: selected ? _midnight : _sage,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
    VoidCallback? onRetry,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _gold, size: 56),

            const SizedBox(height: 20),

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
              style: const TextStyle(color: _sage, fontSize: 13, height: 1.6),
            ),

            if (onRetry != null) ...[
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _announcementList() {
    return StreamBuilder<List<AppAnnouncement>>(
      key: ValueKey('${widget.currentUserId}:${_filter?.name}'),
      stream: _announcements,
      builder: (context, snapshot) {
        if (!_enabled) {
          return const SizedBox.shrink();
        }

        if (snapshot.hasError) {
          return _emptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load announcements',
            message: 'Please check your connection and try again.',
            onRetry: () => setState(_connect),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _gold));
        }

        final items = (snapshot.data ?? <AppAnnouncement>[])
            .where(
              (item) =>
                  item.isValid &&
                  item.authorRole == 'owner' &&
                  item.belongsToAuthor(widget.currentUserId),
            )
            .toList();

        if (items.isEmpty) {
          return _emptyState(
            icon: Icons.campaign_outlined,
            title: 'No announcements yet',
            message:
                'Create announcements to keep your '
                'boarding house tenants informed.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) => _announcementCard(items[index]),
        );
      },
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
      ),

      floatingActionButton: _enabled && widget.onCreateAnnouncement != null
          ? FloatingActionButton.extended(
              onPressed: _creating ? null : _createAnnouncement,
              backgroundColor: _gold,
              foregroundColor: _midnight,
              icon: const Icon(Icons.add),
              label: Text(_creating ? 'Opening...' : 'New announcement'),
            )
          : null,

      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TENANT COMMUNICATION',
                    style: TextStyle(
                      color: _gold,
                      fontSize: 10,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  SizedBox(height: 10),

                  Text(
                    'Keep tenants informed.',
                    style: TextStyle(
                      color: _ivory,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  SizedBox(height: 10),

                  Text(
                    'Manage important notices, house updates '
                    'and boarding house announcements.',
                    style: TextStyle(color: _sage, fontSize: 13, height: 1.6),
                  ),
                ],
              ),
            ),

            if (_enabled) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _filterChip('All', null),
                    _filterChip('Drafts', AnnouncementStatus.draft),
                    _filterChip('Published', AnnouncementStatus.published),
                    _filterChip('Archived', AnnouncementStatus.archived),
                  ],
                ),
              ),

              Expanded(child: _announcementList()),
            ] else
              Expanded(
                child: _emptyState(
                  icon: Icons.lock_outline,
                  title: !_eligible ? 'Access unavailable' : 'Coming soon',
                  message: !_eligible
                      ? 'An active, verified owner account '
                            'is required.'
                      : 'Owner announcements will become '
                            'available after security testing.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
