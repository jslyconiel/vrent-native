import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../config/notification_config.dart';
import '../models/app_announcement.dart';
import '../models/announcement_types.dart';
import '../repositories/announcement_repository.dart';

class OwnerAnnouncementEditorScreen extends StatefulWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;
  final AppAnnouncement? announcement;

  const OwnerAnnouncementEditorScreen({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
    this.announcement,
  });

  @override
  State<OwnerAnnouncementEditorScreen> createState() =>
      _OwnerAnnouncementEditorScreenState();
}

class _OwnerAnnouncementEditorScreenState
    extends State<OwnerAnnouncementEditorScreen> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _elevated = Color(0xFF193D31);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);
  static const _danger = Color(0xFFE57373);

  final _formKey = GlobalKey<FormState>();
  final _repository = AnnouncementRepository();

  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;

  List<_AnnouncementProperty> _properties = [];

  String? _propertyId;

  AnnouncementPriority _priority = AnnouncementPriority.normal;

  DateTime? _expiresAt;

  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.announcement != null;

  bool get _eligible =>
      widget.isVerified &&
      !widget.isSuspended &&
      widget.currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == widget.currentUserId;

  bool get _enabled =>
      _eligible &&
      NotificationConfig.enabled &&
      NotificationConfig.ownerAnnouncementsEnabled;

  bool get _validDraft {
    final item = widget.announcement;

    return item == null ||
        (item.authorId == widget.currentUserId &&
            item.authorRole == 'owner' &&
            item.status == AnnouncementStatus.draft);
  }

  @override
  void initState() {
    super.initState();

    final item = widget.announcement;

    _titleController = TextEditingController(text: item?.title ?? '');

    _bodyController = TextEditingController(text: item?.body ?? '');

    _propertyId = item?.propertyId;
    _priority = item?.priority ?? AnnouncementPriority.normal;

    _expiresAt = item?.expiresAt;

    _loadProperties();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _loadProperties() async {
    if (!_enabled || !_validDraft) {
      setState(() => _loading = false);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final uid = widget.currentUserId;

    try {
      final db = FirebaseFirestore.instance;

      final profile = await db
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.server));

      final user = profile.data();

      if (user == null ||
          user['role'] != 'owner' ||
          user['isVerified'] != true ||
          user['isSuspended'] != false) {
        throw StateError('Owner account unavailable.');
      }

      final snapshot = await db
          .collection('rooms')
          .where('ownerId', isEqualTo: uid)
          .get(const GetOptions(source: Source.server));

      final properties = <_AnnouncementProperty>[];

      for (final document in snapshot.docs) {
        final data = document.data();

        if (data['ownerId'] != uid ||
            data['city'] != 'Oroquieta City' ||
            data['isRestricted'] != false ||
            data['title'] is! String) {
          continue;
        }

        final title = data['title'] as String;

        if (title.trim().isEmpty) continue;

        properties.add(_AnnouncementProperty(id: document.id, title: title));
      }

      properties.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );

      if (!mounted || !_enabled || widget.currentUserId != uid) {
        return;
      }

      setState(() {
        _properties = properties;

        if (!_editing && _propertyId == null && properties.length == 1) {
          _propertyId = properties.first.id;
        }

        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Unable to load eligible properties.';
      });
    }
  }

  bool get _hasEligibleProperty =>
      _properties.any((property) => property.id == _propertyId);

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _selectExpiration() async {
    if (_saving || !_enabled) return;

    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);

    final tomorrow = DateTime(today.year, today.month, today.day + 1);

    final lastDate = DateTime(today.year + 2, today.month, today.day);

    final current = _expiresAt?.toLocal();

    final initialDate =
        current != null &&
            !current.isBefore(tomorrow) &&
            !current.isAfter(lastDate)
        ? current
        : tomorrow;

    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: tomorrow,
      lastDate: lastDate,
      helpText: 'Select expiration date',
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

  Future<void> _saveDraft() async {
    if (!_enabled || !_validDraft || _saving || _loading) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_hasEligibleProperty) {
      _showMessage('Select an eligible property.');
      return;
    }

    if (_expiresAt != null && !_expiresAt!.isAfter(DateTime.now())) {
      _showMessage('Expiration must be in the future.');
      return;
    }

    final uid = widget.currentUserId;
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    final propertyId = _propertyId!;

    setState(() => _saving = true);

    try {
      if (_editing) {
        await _repository.updateDraft(
          announcementId: widget.announcement!.id,
          title: title,
          body: body,
          priority: _priority,
          expiresAt: _expiresAt,
        );
      } else {
        await _repository.createDraft(
          propertyId: propertyId,
          title: title,
          body: body,
          audience: AnnouncementAudience.propertyTenants,
          priority: _priority,
          expiresAt: _expiresAt,
        );
      }

      if (!mounted || !_enabled || widget.currentUserId != uid) {
        return;
      }

      _showMessage(
        _editing
            ? 'Announcement draft updated.'
            : 'Announcement draft created.',
      );

      Navigator.pop(context, true);
    } catch (_) {
      _showMessage(
        'Unable to save draft. Check your account, '
        'property eligibility and connection.',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  InputDecoration _decoration({
    required String label,
    String? hint,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, color: _gold),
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _danger),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        label,
        style: const TextStyle(
          color: _gold,
          fontSize: 11,
          letterSpacing: 1.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _propertyField() {
    return DropdownButtonFormField<String>(
      key: ValueKey('property-${_propertyId ?? "none"}'),
      initialValue: _hasEligibleProperty ? _propertyId : null,
      isExpanded: true,
      dropdownColor: _elevated,
      style: const TextStyle(color: _ivory),
      decoration: _decoration(
        label: 'Boarding house',
        icon: Icons.apartment_outlined,
      ),
      items: _properties.map((property) {
        return DropdownMenuItem<String>(
          value: property.id,
          child: Text(property.title, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: _editing || _saving
          ? null
          : (value) {
              setState(() => _propertyId = value);
            },
      validator: (_) =>
          _hasEligibleProperty ? null : 'An eligible property is required.',
    );
  }

  Widget _audiencePanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: const Row(
        children: [
          Icon(Icons.groups_outlined, color: _gold, size: 30),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Property tenants only',
                  style: TextStyle(color: _ivory, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 5),
                Text(
                  'Only eligible tenants of the selected '
                  'boarding house can receive this notice '
                  'after publication.',
                  style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
                ),
              ],
            ),
          ),
          Icon(Icons.lock_outline, color: _sage, size: 18),
        ],
      ),
    );
  }

  Widget _priorityOption({
    required AnnouncementPriority priority,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    final selected = _priority == priority;

    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      avatar: Icon(icon, size: 17, color: selected ? _midnight : color),
      label: Text(label),
      backgroundColor: _forest,
      selectedColor: color,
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
    final date = _expiresAt;

    return Container(
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: ListTile(
        enabled: !_saving,
        leading: const Icon(Icons.calendar_month_outlined, color: _gold),
        title: Text(
          date == null
              ? 'No expiration date'
              : DateFormat('MMMM d, yyyy').format(date.toLocal()),
          style: const TextStyle(color: _ivory),
        ),
        subtitle: const Text(
          'Optional expiration',
          style: TextStyle(color: _sage),
        ),
        onTap: _saving ? null : _selectExpiration,
        trailing: date == null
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

  Widget _draftNotice() {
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
          Icon(Icons.info_outline, color: _gold),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Saving a draft does not notify tenants. '
              'Your announcement will remain private '
              'until securely published.',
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
            _editing ? 'Edit your announcement.' : 'Create a new announcement.',
            style: const TextStyle(
              color: _ivory,
              fontSize: 27,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Share important updates with your '
            'boarding house community.',
            style: TextStyle(color: _sage, fontSize: 13, height: 1.6),
          ),

          const SizedBox(height: 30),

          _sectionLabel('01 / PROPERTY'),

          _propertyField(),

          const SizedBox(height: 16),

          _audiencePanel(),

          const SizedBox(height: 28),

          _sectionLabel('02 / ANNOUNCEMENT'),

          TextFormField(
            controller: _titleController,
            enabled: !_saving,
            maxLength: 150,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: _ivory),
            decoration: _decoration(
              label: 'Announcement title',
              hint: 'e.g. Scheduled water interruption',
            ),
            validator: (value) {
              final text = value?.trim() ?? '';

              if (text.isEmpty) {
                return 'Enter an announcement title.';
              }

              if (text.length > 150) {
                return 'Maximum of 150 characters.';
              }

              return null;
            },
          ),

          const SizedBox(height: 14),

          TextFormField(
            controller: _bodyController,
            enabled: !_saving,
            minLines: 6,
            maxLines: 12,
            maxLength: 5000,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: _ivory, height: 1.6),
            decoration: _decoration(
              label: 'Announcement message',
              hint: 'Write your notice here...',
            ),
            validator: (value) {
              final text = value?.trim() ?? '';

              if (text.isEmpty) {
                return 'Enter your announcement message.';
              }

              if (text.length > 5000) {
                return 'Maximum of 5000 characters.';
              }

              return null;
            },
          ),

          const SizedBox(height: 28),

          _sectionLabel('03 / PRIORITY'),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _priorityOption(
                priority: AnnouncementPriority.normal,
                label: 'Normal',
                icon: Icons.info_outline,
                color: _gold,
              ),

              _priorityOption(
                priority: AnnouncementPriority.important,
                label: 'Important',
                icon: Icons.priority_high,
                color: const Color(0xFFE6B85C),
              ),

              _priorityOption(
                priority: AnnouncementPriority.urgent,
                label: 'Urgent',
                icon: Icons.warning_amber_rounded,
                color: _danger,
              ),
            ],
          ),

          const SizedBox(height: 28),

          _sectionLabel('04 / EXPIRATION'),

          _expirationField(),

          const SizedBox(height: 28),

          _draftNotice(),

          const SizedBox(height: 24),

          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _saving || !_hasEligibleProperty ? null : _saveDraft,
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

  Widget _messageState({
    required IconData icon,
    required String message,
    bool retry = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _gold, size: 52),

            const SizedBox(height: 18),

            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _sage, height: 1.6),
            ),

            if (retry) ...[
              const SizedBox(height: 16),

              OutlinedButton(
                onPressed: _loadProperties,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (!_enabled || !_validDraft) {
      return _messageState(
        icon: Icons.lock_outline,
        message: 'Announcement editing is currently unavailable.',
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _gold));
    }

    if (_error != null) {
      return _messageState(
        icon: Icons.cloud_off_outlined,
        message: _error!,
        retry: true,
      );
    }

    if (_properties.isEmpty || (_editing && !_hasEligibleProperty)) {
      return _messageState(
        icon: Icons.apartment_outlined,
        message:
            'An eligible, unrestricted boarding house '
            'in Oroquieta City is required.',
        retry: true,
      );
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
          title: Text(_editing ? 'Edit announcement' : 'New announcement'),
        ),
        body: SafeArea(child: _body()),
      ),
    );
  }
}

class _AnnouncementProperty {
  final String id;
  final String title;

  const _AnnouncementProperty({required this.id, required this.title});
}
