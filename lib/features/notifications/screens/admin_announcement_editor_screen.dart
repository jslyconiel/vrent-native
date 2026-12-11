import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../config/notification_config.dart';
import '../models/app_announcement.dart';
import '../models/announcement_types.dart';
import '../repositories/announcement_repository.dart';

class AdminAnnouncementEditorScreen extends StatefulWidget {
  final String currentUserId;
  final String role;
  final bool isSuspended;
  final AppAnnouncement? announcement;

  const AdminAnnouncementEditorScreen({
    super.key,
    required this.currentUserId,
    required this.role,
    this.isSuspended = false,
    this.announcement,
  });

  @override
  State<AdminAnnouncementEditorScreen> createState() =>
      _AdminAnnouncementEditorScreenState();
}

class _AdminAnnouncementEditorScreenState
    extends State<AdminAnnouncementEditorScreen> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);
  static const _danger = Color(0xFFE57373);

  final _formKey = GlobalKey<FormState>();
  final _repository = AnnouncementRepository();

  late final TextEditingController _title;
  late final TextEditingController _body;

  AnnouncementAudience _audience = AnnouncementAudience.allUsers;

  AnnouncementPriority _priority = AnnouncementPriority.normal;

  DateTime? _expiresAt;

  bool _saving = false;
  bool _checking = true;
  bool _authorized = false;

  String? _error;

  bool get _editing => widget.announcement != null;

  bool get _eligible =>
      !widget.isSuspended &&
      ['admin', 'superAdmin'].contains(widget.role) &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _enabled =>
      _eligible &&
      NotificationConfig.enabled &&
      NotificationConfig.systemAnnouncementsEnabled;

  bool get _validDraft {
    final item = widget.announcement;

    return item == null ||
        (item.authorId == widget.currentUserId &&
            item.authorRole == widget.role &&
            item.isSystemAnnouncement &&
            item.status == AnnouncementStatus.draft);
  }

  @override
  void initState() {
    super.initState();

    final item = widget.announcement;

    _title = TextEditingController(text: item?.title ?? '');

    _body = TextEditingController(text: item?.body ?? '');

    _audience = item?.audience ?? AnnouncementAudience.allUsers;

    _priority = item?.priority ?? AnnouncementPriority.normal;

    _expiresAt = item?.expiresAt;

    _checkAccess();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<bool> _verifyProfile() async {
    if (!_enabled || !_validDraft) return false;

    final uid = widget.currentUserId;

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.server));

    final data = snapshot.data();

    return _enabled &&
        FirebaseAuth.instance.currentUser?.uid == uid &&
        data != null &&
        data['role'] == widget.role &&
        data['isSuspended'] == false;
  }

  Future<void> _checkAccess() async {
    if (!mounted) return;

    setState(() {
      _checking = true;
      _authorized = false;
      _error = null;
    });

    try {
      final allowed = await _verifyProfile();

      if (!mounted) return;

      setState(() {
        _authorized = allowed;
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _checking = false;
        _error = 'Unable to verify administrator access.';
      });
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickExpiration() async {
    if (_saving || !_authorized || !_enabled) return;

    final now = DateTime.now();

    final tomorrow = DateTime(now.year, now.month, now.day + 1);

    final lastDate = DateTime(now.year + 2, now.month, now.day);

    final existing = _expiresAt?.toLocal();

    final initialDate =
        existing != null &&
            !existing.isBefore(tomorrow) &&
            !existing.isAfter(lastDate)
        ? existing
        : tomorrow;

    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: tomorrow,
      lastDate: lastDate,
      helpText: 'Announcement expiration',
    );

    if (!mounted || selected == null || !_enabled) {
      return;
    }

    setState(() {
      _expiresAt = DateTime(
        selected.year,
        selected.month,
        selected.day,
        23,
        59,
        59,
      );
    });
  }

  bool get _validAudience => [
    AnnouncementAudience.allRenters,
    AnnouncementAudience.allOwners,
    AnnouncementAudience.allUsers,
  ].contains(_audience);

  Future<void> _saveDraft() async {
    if (_saving || !_enabled || !_authorized || !_validDraft) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (!_validAudience || _priority == AnnouncementPriority.unknown) {
      _message('Select a valid audience and priority.');
      return;
    }

    if (_expiresAt != null && !_expiresAt!.isAfter(DateTime.now())) {
      _message('Expiration must be in the future.');
      return;
    }

    final uid = widget.currentUserId;

    final title = _title.text.trim();
    final body = _body.text.trim();
    final audience = _audience;
    final priority = _priority;
    final expiresAt = _expiresAt;

    setState(() => _saving = true);

    try {
      final allowed = await _verifyProfile();

      if (!mounted || !allowed || !_enabled || widget.currentUserId != uid) {
        throw StateError('Administrator access unavailable.');
      }

      if (_editing) {
        await _repository.updateDraft(
          announcementId: widget.announcement!.id,
          title: title,
          body: body,
          audience: audience,
          priority: priority,
          expiresAt: expiresAt,
        );
      } else {
        await _repository.createDraft(
          title: title,
          body: body,
          audience: audience,
          propertyId: '',
          priority: priority,
          expiresAt: expiresAt,
        );
      }

      if (!mounted || !_enabled || widget.currentUserId != uid) {
        return;
      }

      setState(() => _saving = false);

      _message(
        _editing
            ? 'System announcement draft updated.'
            : 'System announcement draft created.',
      );

      Navigator.of(context).pop(true);
    } catch (_) {
      _message(
        'Unable to save announcement. '
        'Check your permissions and connection.',
      );
    } finally {
      if (mounted && _saving) {
        setState(() => _saving = false);
      }
    }
  }

  InputDecoration _decoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: _sage),
      hintStyle: const TextStyle(color: _sage),
      filled: true,
      fillColor: _forest,
      contentPadding: const EdgeInsets.all(18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _gold),
      ),
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: _gold,
          fontSize: 11,
          letterSpacing: 1.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _audienceOption({
    required AnnouncementAudience value,
    required String title,
    required String description,
    required IconData icon,
  }) {
    final selected = _audience == value;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _saving
              ? null
              : () {
                  setState(() => _audience = value);
                },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: selected ? _gold : _border),
            ),
            child: Row(
              children: [
                Icon(icon, color: _gold, size: 27),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _ivory,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        description,
                        style: const TextStyle(
                          color: _sage,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected ? _gold : _sage,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _priorityOption(
    AnnouncementPriority priority,
    String label,
    Color color,
  ) {
    final selected = _priority == priority;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: color,
      backgroundColor: _forest,
      side: BorderSide(color: selected ? color : _border),
      labelStyle: TextStyle(
        color: selected ? _midnight : _ivory,
        fontWeight: FontWeight.w600,
      ),
      onSelected: _saving
          ? null
          : (_) {
              setState(() => _priority = priority);
            },
    );
  }

  Widget _expirationField() {
    return Container(
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: ListTile(
        leading: const Icon(Icons.calendar_month_outlined, color: _gold),
        title: Text(
          _expiresAt == null
              ? 'No expiration date'
              : DateFormat('MMMM d, yyyy').format(_expiresAt!.toLocal()),
          style: const TextStyle(color: _ivory),
        ),
        subtitle: const Text(
          'Optional expiration',
          style: TextStyle(color: _sage),
        ),
        onTap: _saving ? null : _pickExpiration,
        trailing: _expiresAt == null
            ? const Icon(Icons.chevron_right, color: _gold)
            : IconButton(
                tooltip: 'Remove expiration',
                onPressed: _saving
                    ? null
                    : () {
                        setState(() => _expiresAt = null);
                      },
                icon: const Icon(Icons.close, color: _sage),
              ),
      ),
    );
  }

  Widget _notice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gold.withValues(alpha: 0.30)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.admin_panel_settings_outlined, color: _gold),

          SizedBox(width: 12),

          Expanded(
            child: Text(
              'This is an official VRent announcement. '
              'Saving a draft does not notify users. '
              'Publication requires separate authorization.',
              style: TextStyle(color: _sage, fontSize: 12, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editor() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            _editing
                ? 'Edit system announcement.'
                : 'Create system announcement.',
            style: const TextStyle(
              color: _ivory,
              fontSize: 27,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Keep the VRent community in '
            'Oroquieta City informed.',
            style: TextStyle(color: _sage, height: 1.6),
          ),

          const SizedBox(height: 28),

          _section('01 / TARGET AUDIENCE'),

          _audienceOption(
            value: AnnouncementAudience.allUsers,
            title: 'All VRent users',
            description: 'Active renters and boarding house owners.',
            icon: Icons.groups_outlined,
          ),

          _audienceOption(
            value: AnnouncementAudience.allRenters,
            title: 'Renters only',
            description: 'Active renter accounts across VRent.',
            icon: Icons.person_outline,
          ),

          _audienceOption(
            value: AnnouncementAudience.allOwners,
            title: 'Owners only',
            description: 'Active boarding house owner accounts.',
            icon: Icons.apartment_outlined,
          ),

          const SizedBox(height: 24),

          _section('02 / ANNOUNCEMENT CONTENT'),

          TextFormField(
            controller: _title,
            enabled: !_saving,
            maxLength: 150,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: _ivory),
            decoration: _decoration(
              'Announcement title',
              hint: 'e.g. Scheduled system maintenance',
            ),
            validator: (value) {
              final text = value?.trim() ?? '';

              if (text.isEmpty) {
                return 'Enter a title.';
              }

              if (text.length > 150) {
                return 'Maximum of 150 characters.';
              }

              return null;
            },
          ),

          const SizedBox(height: 14),

          TextFormField(
            controller: _body,
            enabled: !_saving,
            minLines: 6,
            maxLines: 12,
            maxLength: 5000,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: _ivory, height: 1.6),
            decoration: _decoration(
              'Announcement message',
              hint: 'Write your official notice...',
            ),
            validator: (value) {
              final text = value?.trim() ?? '';

              if (text.isEmpty) {
                return 'Enter a message.';
              }

              if (text.length > 5000) {
                return 'Maximum of 5000 characters.';
              }

              return null;
            },
          ),

          const SizedBox(height: 28),

          _section('03 / PRIORITY'),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _priorityOption(AnnouncementPriority.normal, 'Normal', _gold),

              _priorityOption(
                AnnouncementPriority.important,
                'Important',
                const Color(0xFFE6B85C),
              ),

              _priorityOption(AnnouncementPriority.urgent, 'Urgent', _danger),
            ],
          ),

          const SizedBox(height: 28),

          _section('04 / EXPIRATION'),

          _expirationField(),

          const SizedBox(height: 28),

          _notice(),

          const SizedBox(height: 24),

          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _saveDraft,
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _midnight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _midnight,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                _saving
                    ? 'Saving...'
                    : _editing
                    ? 'Update draft'
                    : 'Save draft',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageState(String message, {bool retry = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.admin_panel_settings_outlined,
              color: _gold,
              size: 52,
            ),

            const SizedBox(height: 18),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _sage, height: 1.6),
            ),

            if (retry) ...[
              const SizedBox(height: 16),

              OutlinedButton(
                onPressed: _checkAccess,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _content() {
    if (!_enabled || !_validDraft) {
      return _messageState('System announcement editing is unavailable.');
    }

    if (_checking) {
      return const Center(child: CircularProgressIndicator(color: _gold));
    }

    if (_error != null) {
      return _messageState(_error!, retry: true);
    }

    if (!_authorized) {
      return _messageState('An authorized administrator account is required.');
    }

    return _editor();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: _midnight,
        appBar: AppBar(
          backgroundColor: _midnight,
          foregroundColor: _ivory,
          title: Text(
            _editing ? 'Edit announcement' : 'New system announcement',
          ),
        ),
        body: SafeArea(child: _content()),
      ),
    );
  }
}
