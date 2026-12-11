import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';
import '../../models/app_user.dart';

import '../../repositories/admin_repository.dart';
import '../../repositories/owner_verification_actions.dart';

import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_stat_card.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_empty_state.dart';

class AdminVerificationScreen extends StatefulWidget {
  final AppUser user;

  const AdminVerificationScreen({super.key, required this.user});

  @override
  State<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}

class _AdminVerificationScreenState extends State<AdminVerificationScreen> {
  final _repository = AdminRepository();

  final _actions = OwnerVerificationActions();

  final _searchController = TextEditingController();

  final Set<String> _busyOwners = {};

  late Stream<List<AppUser>> _ownersStream;

  String _search = '';
  String _filter = 'All owners';

  static const _filters = ['All owners', 'Unverified', 'Verified', 'Suspended'];

  bool get _authorized =>
      RBAC.hasPermission(widget.user, Permission.verifyOwners);

  @override
  void initState() {
    super.initState();

    _ownersStream = _authorized
        ? _repository.watchOwners()
        : const Stream<List<AppUser>>.empty();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    if (!_authorized) return;

    setState(() {
      _ownersStream = _repository.watchOwners();
    });
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _initials(String name) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return initials.isEmpty ? 'O' : initials;
  }

  List<AppUser> _filteredOwners(List<AppUser> owners) {
    final query = _search.trim().toLowerCase();

    final result = owners.where((owner) {
      final matchesSearch =
          query.isEmpty ||
          owner.fullName.toLowerCase().contains(query) ||
          owner.email.toLowerCase().contains(query) ||
          owner.uid.toLowerCase().contains(query);

      final matchesFilter = switch (_filter) {
        'Unverified' => !owner.isVerified && !owner.isSuspended,
        'Verified' => owner.isVerified && !owner.isSuspended,
        'Suspended' => owner.isSuspended,
        _ => true,
      };

      return matchesSearch && matchesFilter;
    }).toList();

    result.sort(
      (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
    );

    return result;
  }

  void _resetFilters() {
    _searchController.clear();

    setState(() {
      _search = '';
      _filter = 'All owners';
    });
  }

  Future<void> _changeVerification(AppUser owner) async {
    if (!_authorized || _busyOwners.contains(owner.uid)) {
      return;
    }

    final approve = !owner.isVerified;

    if (approve && owner.isSuspended) {
      _message('Reactivate this account before approval.');
      return;
    }

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _VerificationDialog(owner: owner, approve: approve),
    );

    if (!mounted || reason == null) return;

    setState(() {
      _busyOwners.add(owner.uid);
    });

    try {
      await _actions.setVerification(
        ownerUid: owner.uid,
        verified: approve,
        reason: reason,
      );

      _message(
        approve
            ? 'Owner verification approved.'
            : 'Owner verification revoked.',
      );
    } catch (_) {
      _message(
        'Unable to update verification. '
        'Check permissions and refresh the directory.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busyOwners.remove(owner.uid);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) {
      return const Center(child: Text('Access denied.'));
    }

    return StreamBuilder<List<AppUser>>(
      stream: _ownersStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Verification unavailable',
            description:
                'Check your Firebase connection '
                'and administrative permissions.',
            actionLabel: 'Try again',
            onAction: _reload,
          );
        }

        if (!snapshot.hasData) {
          return const PremiumLoading(message: 'Retrieving property owners...');
        }

        final owners = snapshot.data!;
        final filtered = _filteredOwners(owners);

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 850;

            return SingleChildScrollView(
              padding: EdgeInsets.all(wide ? 32 : 18),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1450),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(),

                      const SizedBox(height: 24),

                      _statistics(owners),

                      const SizedBox(height: 24),

                      _reviewNotice(),

                      const SizedBox(height: 24),

                      _searchPanel(),

                      const SizedBox(height: 24),

                      Text(
                        '${filtered.length} owners found',
                        style: const TextStyle(color: AppColors.sage),
                      ),

                      const SizedBox(height: 16),

                      if (filtered.isEmpty)
                        PremiumEmptyState(
                          icon: Icons.verified_user_outlined,
                          title: 'No matching owners',
                          description:
                              'Try changing your '
                              'search or filters.',
                          actionLabel: 'Reset filters',
                          onAction: _resetFilters,
                        )
                      else
                        _ownerGrid(filtered),

                      const SizedBox(height: 32),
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

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PARTNER TRUST & COMPLIANCE', style: AppTheme.eyebrow()),
              const SizedBox(height: 12),
              Text(
                'Owner verification.',
                style: AppTheme.editorial(fontSize: 40),
              ),
              const SizedBox(height: 12),
              const Text(
                'Manage verified property partners '
                'and maintain marketplace standards.',
                style: TextStyle(color: AppColors.sage, height: 1.6),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Refresh owners',
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded, color: AppColors.gold),
        ),
      ],
    );
  }

  Widget _statistics(List<AppUser> owners) {
    final verified = owners
        .where((owner) => owner.isVerified && !owner.isSuspended)
        .length;

    final unverified = owners
        .where((owner) => !owner.isVerified && !owner.isSuspended)
        .length;

    final suspended = owners.where((owner) => owner.isSuspended).length;

    final cards = [
      PremiumStatCard(
        title: 'Registered owners',
        value: '${owners.length}',
        icon: Icons.people_outline,
      ),
      PremiumStatCard(
        title: 'Verified owners',
        value: '$verified',
        icon: Icons.verified_user_outlined,
        accent: AppColors.success,
      ),
      PremiumStatCard(
        title: 'Unverified owners',
        value: '$unverified',
        icon: Icons.pending_actions_outlined,
        accent: AppColors.warning,
      ),
      PremiumStatCard(
        title: 'Suspended owners',
        value: '$suspended',
        icon: Icons.block_outlined,
        accent: AppColors.error,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 4
            : constraints.maxWidth >= 300
            ? 2
            : 1;

        const spacing = 14.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map((card) => SizedBox(width: width, child: card))
              .toList(),
        );
      },
    );
  }

  Widget _reviewNotice() {
    return GlassPanel(
      goldBorder: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.gold, size: 30),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Responsible verification',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Supporting document uploads are '
                  'not integrated yet. Approve only '
                  'after independently reviewing '
                  'the required owner documents.',
                  style: TextStyle(color: AppColors.sage, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchPanel() {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _search = value);
            },
            decoration: const InputDecoration(
              hintText: 'Search owner name, email or UID',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 20),
          Text('VERIFICATION STATUS', style: AppTheme.eyebrow()),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _filters
                .map(
                  (filter) => ChoiceChip(
                    label: Text(filter),
                    selected: _filter == filter,
                    onSelected: (_) {
                      setState(() => _filter = filter);
                    },
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _resetFilters,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset filters'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ownerGrid(List<AppUser> owners) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 950 ? 2 : 1;

        const spacing = 16.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: owners
              .map((owner) => SizedBox(width: width, child: _ownerCard(owner)))
              .toList(),
        );
      },
    );
  }

  Widget _ownerCard(AppUser owner) {
    final busy = _busyOwners.contains(owner.uid);

    final statusColor = owner.isSuspended
        ? AppColors.error
        : owner.isVerified
        ? AppColors.success
        : AppColors.warning;

    final status = owner.isSuspended
        ? 'Suspended'
        : owner.isVerified
        ? 'Verified owner'
        : 'Unverified owner';

    final canChange =
        _authorized && !busy && (!owner.isSuspended || owner.isVerified);

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 29,
                  backgroundColor: AppColors.elevated,
                  child: Text(
                    _initials(owner.fullName),
                    style: AppTheme.editorial(
                      fontSize: 24,
                      color: AppColors.gold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        owner.fullName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        owner.email,
                        style: const TextStyle(
                          color: AppColors.sage,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Owner details',
                  onPressed: () => _showDetails(owner),
                  icon: const Icon(Icons.info_outline, color: AppColors.gold),
                ),
              ],
            ),

            const SizedBox(height: 20),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: statusColor.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    owner.isSuspended
                        ? Icons.block
                        : owner.isVerified
                        ? Icons.verified_outlined
                        : Icons.schedule,
                    color: statusColor,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            const Divider(),

            const SizedBox(height: 12),

            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.description_outlined,
                  color: AppColors.sage,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Document review must be '
                    'completed independently.',
                    style: TextStyle(
                      color: AppColors.sage,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            SizedBox(
              width: double.infinity,
              child: PremiumButton(
                label: owner.isVerified
                    ? 'Revoke verification'
                    : 'Approve verification',
                icon: owner.isVerified
                    ? Icons.remove_moderator_outlined
                    : Icons.verified_user_outlined,
                outlined: owner.isVerified,
                loading: busy,
                onPressed: canChange ? () => _changeVerification(owner) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetails(AppUser owner) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('Owner details', style: AppTheme.editorial(fontSize: 28)),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _detail('Full name', owner.fullName),
                  _detail('Email address', owner.email),
                  _detail('Account ID', owner.uid),
                  _detail('Account role', 'Property Owner'),
                  _detail(
                    'Verification',
                    owner.isVerified ? 'Verified' : 'Unverified',
                  ),
                  _detail(
                    'Account restriction',
                    owner.isSuspended ? 'Suspended' : 'Not suspended',
                  ),
                  _detail(
                    'Supporting documents',
                    'Upload module not integrated',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detail(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),
          const SizedBox(height: 6),
          SelectableText(value),
        ],
      ),
    );
  }
}

class _VerificationDialog extends StatefulWidget {
  final AppUser owner;
  final bool approve;

  const _VerificationDialog({required this.owner, required this.approve});

  @override
  State<_VerificationDialog> createState() => _VerificationDialogState();
}

class _VerificationDialogState extends State<_VerificationDialog> {
  final _reasonController = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  bool _documentsReviewed = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      icon: Icon(
        widget.approve
            ? Icons.verified_user_outlined
            : Icons.remove_moderator_outlined,
        size: 44,
        color: widget.approve ? AppColors.success : AppColors.warning,
      ),
      title: Text(widget.approve ? 'Approve owner?' : 'Revoke verification?'),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.owner.fullName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                Text(
                  widget.approve
                      ? 'This owner will gain permission '
                            'to manage property listings, '
                            'subject to other security checks.'
                      : 'This owner will lose verified-owner '
                            'property management permissions. '
                            'Existing published listings require '
                            'separate moderation.',
                  style: const TextStyle(color: AppColors.sage, height: 1.6),
                ),

                const SizedBox(height: 20),

                if (widget.approve)
                  Material(
                    color: Colors.transparent,
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _documentsReviewed,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'I have independently reviewed '
                        'the required supporting documents.',
                        style: TextStyle(fontSize: 13),
                      ),
                      onChanged: (value) {
                        setState(() {
                          _documentsReviewed = value ?? false;
                        });
                      },
                    ),
                  ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _reasonController,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Verification reason',
                    hintText: 'Explain the administrative decision.',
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
        PremiumButton(
          label: 'Confirm',
          onPressed: widget.approve && !_documentsReviewed
              ? null
              : () {
                  if (!_formKey.currentState!.validate()) {
                    return;
                  }

                  Navigator.pop(context, _reasonController.text.trim());
                },
        ),
      ],
    );
  }
}
