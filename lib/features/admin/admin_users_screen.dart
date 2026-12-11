import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';
import '../../models/app_user.dart';
import '../../repositories/admin_repository.dart';
import '../../repositories/admin_user_actions.dart';

import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_stat_card.dart';
import '../../shared/widgets/premium_empty_state.dart';

class AdminUsersScreen extends StatefulWidget {
  final AppUser user;

  const AdminUsersScreen({super.key, required this.user});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _repository = AdminRepository();

  final _actions = AdminUserActions();

  final _searchController = TextEditingController();

  final Set<String> _busyUsers = {};

  late Stream<List<AppUser>> _usersStream;

  String _search = '';
  String _filter = 'All';
  String _status = 'All statuses';

  static const _filters = ['All', 'Renters', 'Owners', 'Admins'];

  static const _statuses = ['All statuses', 'Active', 'Suspended'];

  bool get _authorized =>
      RBAC.hasPermission(widget.user, Permission.manageUsers);

  @override
  void initState() {
    super.initState();

    _usersStream = _authorized
        ? _repository.watchUsers()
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
      _usersStream = _repository.watchUsers();
    });
  }

  String _roleName(UserRole role) {
    return switch (role) {
      UserRole.renter => 'Renter',
      UserRole.owner => 'Property Owner',
      UserRole.admin => 'Administrator',
      UserRole.superAdmin => 'Super Administrator',
    };
  }

  Color _roleColor(UserRole role) {
    return switch (role) {
      UserRole.renter => AppColors.sage,
      UserRole.owner => AppColors.success,
      UserRole.admin => AppColors.gold,
      UserRole.superAdmin => AppColors.champagne,
    };
  }

  IconData _roleIcon(UserRole role) {
    return switch (role) {
      UserRole.renter => Icons.person_outline,
      UserRole.owner => Icons.apartment_outlined,
      UserRole.admin => Icons.admin_panel_settings_outlined,
      UserRole.superAdmin => Icons.security,
    };
  }

  String _initials(String name) {
    final result = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return result.isEmpty ? 'U' : result;
  }

  bool _canRestrict(AppUser target) {
    return _authorized &&
        target.uid != widget.user.uid &&
        (target.role == UserRole.renter || target.role == UserRole.owner);
  }

  List<AppUser> _filteredUsers(List<AppUser> users) {
    final query = _search.trim().toLowerCase();

    final result = users.where((user) {
      final matchesSearch =
          query.isEmpty ||
          user.fullName.toLowerCase().contains(query) ||
          user.email.toLowerCase().contains(query) ||
          user.uid.toLowerCase().contains(query);

      final matchesRole = switch (_filter) {
        'Renters' => user.role == UserRole.renter,
        'Owners' => user.role == UserRole.owner,
        'Admins' =>
          user.role == UserRole.admin || user.role == UserRole.superAdmin,
        _ => true,
      };

      final matchesStatus = switch (_status) {
        'Active' => !user.isSuspended,
        'Suspended' => user.isSuspended,
        _ => true,
      };

      return matchesSearch && matchesRole && matchesStatus;
    }).toList();

    result.sort(
      (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
    );

    return result;
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _search = '';
      _filter = 'All';
      _status = 'All statuses';
    });
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _changeStatus(AppUser target) async {
    if (!_canRestrict(target) || _busyUsers.contains(target.uid)) {
      return;
    }

    final suspended = !target.isSuspended;

    final reason = await showDialog<String>(
      context: context,
      builder: (_) =>
          _AccountActionDialog(target: target, suspended: suspended),
    );

    if (!mounted || reason == null) return;

    setState(() {
      _busyUsers.add(target.uid);
    });

    try {
      await _actions.setSuspended(
        targetUid: target.uid,
        suspended: suspended,
        reason: reason,
      );

      _message(
        suspended
            ? 'Account suspended successfully.'
            : 'Account reactivated successfully.',
      );
    } catch (_) {
      _message(
        'Unable to change account status. '
        'Check permissions or refresh the directory.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busyUsers.remove(target.uid);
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
      stream: _usersStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Directory unavailable',
            description:
                'Check your administrative permissions '
                'and Firestore connection.',
            actionLabel: 'Try again',
            onAction: _reload,
          );
        }

        if (!snapshot.hasData) {
          return const PremiumLoading(message: 'Retrieving user accounts...');
        }

        final users = snapshot.data!;

        final filtered = _filteredUsers(users);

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

                      _statistics(users),

                      const SizedBox(height: 24),

                      _searchPanel(),

                      const SizedBox(height: 24),

                      Text(
                        '${filtered.length} accounts found',
                        style: const TextStyle(color: AppColors.sage),
                      ),

                      const SizedBox(height: 16),

                      if (filtered.isEmpty)
                        PremiumEmptyState(
                          icon: Icons.people_outline,
                          title: 'No accounts found',
                          description:
                              'Try another search or '
                              'change your filters.',
                          actionLabel: 'Clear filters',
                          onAction: _clearFilters,
                        )
                      else
                        _userGrid(filtered),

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
              Text('COMMUNITY MANAGEMENT', style: AppTheme.eyebrow()),
              const SizedBox(height: 12),
              Text('User directory.', style: AppTheme.editorial(fontSize: 40)),
              const SizedBox(height: 12),
              const Text(
                'Manage registered renters, owners '
                'and administrative accounts.',
                style: TextStyle(color: AppColors.sage, height: 1.6),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Refresh directory',
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded, color: AppColors.gold),
        ),
      ],
    );
  }

  Widget _statistics(List<AppUser> users) {
    final suspended = users.where((user) => user.isSuspended).length;

    final owners = users.where((user) => user.role == UserRole.owner).length;

    final cards = [
      PremiumStatCard(
        title: 'Total accounts',
        value: '${users.length}',
        icon: Icons.people_outline,
      ),
      PremiumStatCard(
        title: 'Active accounts',
        value: '${users.length - suspended}',
        icon: Icons.check_circle_outline,
        accent: AppColors.success,
      ),
      PremiumStatCard(
        title: 'Property owners',
        value: '$owners',
        icon: Icons.apartment_outlined,
        accent: AppColors.champagne,
      ),
      PremiumStatCard(
        title: 'Suspended accounts',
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
            decoration: InputDecoration(
              hintText: 'Search name, email or UID',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();

                        setState(() => _search = '');
                      },
                    )
                  : null,
            ),
          ),

          const SizedBox(height: 20),

          Text('ACCOUNT ROLE', style: AppTheme.eyebrow()),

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

          const SizedBox(height: 20),

          DropdownButtonFormField<String>(
            key: ValueKey(_status),
            initialValue: _status,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Account status',
              prefixIcon: Icon(Icons.filter_list),
            ),
            items: _statuses
                .map(
                  (status) =>
                      DropdownMenuItem(value: status, child: Text(status)),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;

              setState(() => _status = value);
            },
          ),

          const SizedBox(height: 12),

          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset filters'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _userGrid(List<AppUser> users) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000 ? 2 : 1;

        const spacing = 16.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: users
              .map((user) => SizedBox(width: width, child: _userCard(user)))
              .toList(),
        );
      },
    );
  }

  Widget _userCard(AppUser user) {
    final busy = _busyUsers.contains(user.uid);

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.elevated,
                  child: Text(
                    _initials(user.fullName),
                    style: AppTheme.editorial(
                      fontSize: 23,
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
                        user.fullName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        user.email,
                        style: const TextStyle(
                          color: AppColors.sage,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                IconButton(
                  tooltip: 'View account details',
                  onPressed: () {
                    _showDetails(user);
                  },
                  icon: const Icon(Icons.info_outline, color: AppColors.gold),
                ),
              ],
            ),

            const SizedBox(height: 20),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _badge(
                  _roleName(user.role),
                  _roleColor(user.role),
                  _roleIcon(user.role),
                ),
                _badge(
                  user.isSuspended ? 'Suspended' : 'Active',
                  user.isSuspended ? AppColors.error : AppColors.success,
                  user.isSuspended ? Icons.block : Icons.check_circle_outline,
                ),
                if (user.role == UserRole.owner)
                  _badge(
                    user.isVerified ? 'Verified' : 'Unverified',
                    user.isVerified ? AppColors.success : AppColors.warning,
                    user.isVerified
                        ? Icons.verified_outlined
                        : Icons.pending_outlined,
                  ),
              ],
            ),

            const SizedBox(height: 20),

            const Divider(),

            const SizedBox(height: 12),

            if (_canRestrict(user))
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _changeStatus(user),
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          user.isSuspended
                              ? Icons.check_circle_outline
                              : Icons.block_outlined,
                        ),
                  label: Text(
                    user.isSuspended ? 'Reactivate account' : 'Suspend account',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: user.isSuspended
                        ? AppColors.success
                        : AppColors.error,
                    side: BorderSide(
                      color: user.isSuspended
                          ? AppColors.success
                          : AppColors.error,
                    ),
                  ),
                ),
              )
            else
              const Row(
                children: [
                  Icon(Icons.lock_outline, color: AppColors.gold, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Protected administrative account',
                      style: TextStyle(color: AppColors.sage, fontSize: 12),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  void _showDetails(AppUser user) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          title: Text(
            'Account details',
            style: AppTheme.editorial(fontSize: 28),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: AppColors.elevated,
                      child: Text(
                        _initials(user.fullName),
                        style: AppTheme.editorial(
                          fontSize: 30,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _detail('Full name', user.fullName),
                  _detail('Email', user.email),
                  _detail('User ID', user.uid),
                  _detail('Account role', _roleName(user.role)),
                  _detail(
                    'Account status',
                    user.isSuspended ? 'Suspended' : 'Active',
                  ),
                  if (user.role == UserRole.owner)
                    _detail(
                      'Owner verification',
                      user.isVerified ? 'Verified' : 'Unverified',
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

class _AccountActionDialog extends StatefulWidget {
  final AppUser target;
  final bool suspended;

  const _AccountActionDialog({required this.target, required this.suspended});

  @override
  State<_AccountActionDialog> createState() => _AccountActionDialogState();
}

class _AccountActionDialogState extends State<_AccountActionDialog> {
  final _controller = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      icon: Icon(
        widget.suspended ? Icons.block_outlined : Icons.check_circle_outline,
        size: 42,
        color: widget.suspended ? AppColors.error : AppColors.success,
      ),
      title: Text(
        widget.suspended ? 'Suspend account?' : 'Reactivate account?',
      ),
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
                  widget.target.fullName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.suspended
                      ? 'This account will lose access '
                            'to protected VRent operations.'
                      : 'This account will regain access '
                            'to permitted VRent operations.',
                  style: const TextStyle(color: AppColors.sage, height: 1.6),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _controller,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Reason',
                    hintText: 'Explain the account status change.',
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
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        PremiumButton(
          label: 'Confirm',
          onPressed: () {
            if (!_formKey.currentState!.validate()) {
              return;
            }

            Navigator.pop(context, _controller.text.trim());
          },
        ),
      ],
    );
  }
}
