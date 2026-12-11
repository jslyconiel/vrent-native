import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';

import '../../models/app_user.dart';

import '../../repositories/admin_repository.dart';
import '../../services/role_management_actions.dart';

import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_stat_card.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_empty_state.dart';

class AdminRolesScreen extends StatefulWidget {
  final AppUser user;

  const AdminRolesScreen({super.key, required this.user});

  @override
  State<AdminRolesScreen> createState() => _AdminRolesScreenState();
}

class _AdminRolesScreenState extends State<AdminRolesScreen> {
  final _repository = AdminRepository();
  final _actions = RoleManagementActions();

  final _searchController = TextEditingController();
  final Set<String> _busy = {};

  late Stream<List<AppUser>> _stream;

  String _search = '';
  String _filter = 'All accounts';

  static const _filters = [
    'All accounts',
    'Super Admins',
    'Administrators',
    'Owners',
    'Renters',
    'Suspended',
  ];

  bool get _authorized =>
      widget.user.role == UserRole.superAdmin &&
      RBAC.hasPermission(widget.user, Permission.assignRoles);

  @override
  void initState() {
    super.initState();
    _stream = _repository.watchUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _roleLabel(UserRole role) {
    return switch (role) {
      UserRole.superAdmin => 'Super Administrator',
      UserRole.admin => 'Administrator',
      UserRole.owner => 'Property Owner',
      UserRole.renter => 'Renter',
    };
  }

  IconData _roleIcon(UserRole role) {
    return switch (role) {
      UserRole.superAdmin => Icons.security,
      UserRole.admin => Icons.admin_panel_settings_outlined,
      UserRole.owner => Icons.apartment_outlined,
      UserRole.renter => Icons.person_outline,
    };
  }

  Color _roleColor(UserRole role) {
    return switch (role) {
      UserRole.superAdmin => AppColors.gold,
      UserRole.admin => AppColors.champagne,
      UserRole.owner => AppColors.success,
      UserRole.renter => AppColors.sage,
    };
  }

  bool _canPromote(AppUser account) {
    return _authorized &&
        account.uid != widget.user.uid &&
        account.role == UserRole.renter &&
        !account.isSuspended;
  }

  bool _canRevoke(AppUser account) {
    return _authorized &&
        account.uid != widget.user.uid &&
        account.role == UserRole.admin;
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2);

    final result = parts.map((part) => part[0].toUpperCase()).join();

    return result.isEmpty ? 'U' : result;
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _reload() {
    setState(() {
      _stream = _repository.watchUsers();
    });
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _search = '';
      _filter = 'All accounts';
    });
  }

  List<AppUser> _filteredAccounts(List<AppUser> accounts) {
    final query = _search.trim().toLowerCase();

    final result = accounts.where((account) {
      final searchable = [
        account.fullName,
        account.email,
        account.uid,
        _roleLabel(account.role),
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchable.contains(query);

      final matchesFilter = switch (_filter) {
        'Super Admins' => account.role == UserRole.superAdmin,
        'Administrators' => account.role == UserRole.admin,
        'Owners' => account.role == UserRole.owner,
        'Renters' => account.role == UserRole.renter,
        'Suspended' => account.isSuspended,
        _ => true,
      };

      return matchesSearch && matchesFilter;
    }).toList();

    int priority(UserRole role) {
      return switch (role) {
        UserRole.superAdmin => 0,
        UserRole.admin => 1,
        UserRole.owner => 2,
        UserRole.renter => 3,
      };
    }

    result.sort((a, b) {
      final comparison = priority(a.role).compareTo(priority(b.role));

      if (comparison != 0) return comparison;

      return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
    });

    return result;
  }

  Future<void> _changeRole(AppUser account, {required bool promote}) async {
    if (_busy.contains(account.uid)) return;

    if (promote && !_canPromote(account)) return;
    if (!promote && !_canRevoke(account)) return;

    final reason = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RoleChangeDialog(account: account, promote: promote),
    );

    if (!mounted || reason == null) return;

    setState(() => _busy.add(account.uid));

    try {
      await _actions.changeRole(
        targetUid: account.uid,
        newRole: promote ? 'admin' : 'renter',
        reason: reason,
      );

      _message(
        promote
            ? 'Administrator appointed successfully.'
            : 'Administrative access revoked.',
      );
    } catch (error) {
      _message('Role modification failed: $error');
    } finally {
      if (mounted) {
        setState(() => _busy.remove(account.uid));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) {
      return const PremiumEmptyState(
        icon: Icons.lock_outline,
        title: 'Access restricted',
        description: 'Only Super Administrators can manage roles.',
      );
    }

    return StreamBuilder<List<AppUser>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load accounts',
            description: 'Check your permissions and connection.',
            actionLabel: 'Try again',
            onAction: _reload,
          );
        }

        if (!snapshot.hasData) {
          return const PremiumLoading(
            message: 'Loading administrative accounts...',
          );
        }

        final accounts = snapshot.data!;
        final filtered = _filteredAccounts(accounts);

        return LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.all(constraints.maxWidth >= 850 ? 32 : 18),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1450),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(),

                      const SizedBox(height: 28),

                      _statistics(accounts),

                      const SizedBox(height: 24),

                      _securityNotice(),

                      const SizedBox(height: 24),

                      _searchBar(),

                      const SizedBox(height: 16),

                      _filterBar(),

                      const SizedBox(height: 28),

                      Text(
                        'Account directory',
                        style: AppTheme.editorial(fontSize: 30),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        '${filtered.length} of '
                        '${accounts.length} accounts',
                        style: const TextStyle(color: AppColors.sage),
                      ),

                      const SizedBox(height: 20),

                      if (filtered.isEmpty)
                        PremiumEmptyState(
                          icon: Icons.search_off,
                          title: 'No matching accounts',
                          description: 'Try another search or filter.',
                          actionLabel: 'Clear filters',
                          onAction: _clearFilters,
                        )
                      else
                        _accountGrid(filtered),

                      const SizedBox(height: 30),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('SUPER ADMIN EXCLUSIVE', style: AppTheme.eyebrow()),

        const SizedBox(height: 12),

        Text('Role management.', style: AppTheme.editorial(fontSize: 42)),

        const SizedBox(height: 12),

        const Text(
          'Manage administrative authority and '
          'protect the integrity of the VRent platform.',
          style: TextStyle(color: AppColors.sage, height: 1.6),
        ),

        const SizedBox(height: 20),

        PremiumButton(
          label: 'Refresh accounts',
          icon: Icons.refresh,
          outlined: true,
          onPressed: _reload,
        ),
      ],
    );
  }

  Widget _statistics(List<AppUser> accounts) {
    final superAdmins = accounts
        .where((account) => account.role == UserRole.superAdmin)
        .length;

    final admins = accounts
        .where((account) => account.role == UserRole.admin)
        .length;

    final eligible = accounts.where(_canPromote).length;

    final cards = [
      PremiumStatCard(
        title: 'Total accounts',
        value: '${accounts.length}',
        icon: Icons.people_outline,
      ),

      PremiumStatCard(
        title: 'Super Admins',
        value: '$superAdmins',
        icon: Icons.security,
        accent: AppColors.gold,
      ),

      PremiumStatCard(
        title: 'Administrators',
        value: '$admins',
        icon: Icons.admin_panel_settings_outlined,
        accent: AppColors.champagne,
      ),

      PremiumStatCard(
        title: 'Eligible renters',
        value: '$eligible',
        icon: Icons.person_add_outlined,
        accent: AppColors.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 4
            : constraints.maxWidth >= 450
            ? 2
            : 1;

        const spacing = 14.0;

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
    return GlassPanel(
      goldBorder: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.gold, size: 32),

          const SizedBox(width: 14),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Protected administrative workspace',
                  style: TextStyle(
                    color: AppColors.champagne,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                SizedBox(height: 10),

                Text(
                  'Every role modification requires a '
                  'reason and an audit record. '
                  'Owner accounts, Super Administrators '
                  'and your own role are protected.',
                  style: TextStyle(color: AppColors.sage, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _search = value);
      },
      decoration: InputDecoration(
        hintText: 'Search name, email or account ID...',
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

  Widget _filterBar() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: _filters.map((filter) {
        final selected = _filter == filter;

        return ChoiceChip(
          label: Text(filter),
          selected: selected,
          selectedColor: AppColors.gold,
          labelStyle: TextStyle(
            color: selected ? AppColors.background : AppColors.ivory,
            fontWeight: FontWeight.w600,
          ),
          onSelected: (_) {
            setState(() => _filter = filter);
          },
        );
      }).toList(),
    );
  }

  Widget _accountGrid(List<AppUser> accounts) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850 ? 2 : 1;

        const spacing = 16.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: accounts.map((account) {
            return SizedBox(width: width, child: _accountCard(account));
          }).toList(),
        );
      },
    );
  }

  Widget _accountCard(AppUser account) {
    final color = _roleColor(account.role);
    final busy = _busy.contains(account.uid);

    final ownAccount = account.uid == widget.user.uid;

    final protected =
        ownAccount ||
        account.role == UserRole.superAdmin ||
        account.role == UserRole.owner;

    return GlassPanel(
      goldBorder: account.role == UserRole.superAdmin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 27,
                backgroundColor: AppColors.elevated,
                child: Text(
                  _initials(account.fullName),
                  style: AppTheme.editorial(fontSize: 20, color: color),
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.fullName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      account.email,
                      style: const TextStyle(
                        color: AppColors.sage,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      _roleLabel(account.role),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(_roleIcon(account.role), color: color),
            ],
          ),

          const SizedBox(height: 18),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(
                account.isSuspended ? 'Suspended' : 'Active',
                account.isSuspended ? AppColors.error : AppColors.success,
              ),

              if (ownAccount) _chip('Your account', AppColors.gold),

              if (protected) _chip('Protected role', AppColors.sage),
            ],
          ),

          const SizedBox(height: 16),

          const Divider(),

          const SizedBox(height: 12),

          TextButton.icon(
            onPressed: () => _showDetails(account),
            icon: const Icon(Icons.info_outline),
            label: const Text('Account details'),
          ),

          const SizedBox(height: 10),

          if (_canPromote(account))
            PremiumButton(
              label: 'Appoint administrator',
              icon: Icons.person_add_outlined,
              loading: busy,
              onPressed: busy
                  ? null
                  : () => _changeRole(account, promote: true),
            )
          else if (_canRevoke(account))
            OutlinedButton.icon(
              onPressed: busy
                  ? null
                  : () => _changeRole(account, promote: false),
              icon: const Icon(Icons.remove_moderator),
              label: Text(busy ? 'Processing...' : 'Revoke administrator'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.all(16),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline,
                    color: AppColors.sage,
                    size: 18,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      protected
                          ? 'This role cannot be modified.'
                          : 'Account is not eligible.',
                      style: const TextStyle(
                        color: AppColors.sage,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _showDetails(AppUser account) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          icon: Icon(
            _roleIcon(account.role),
            color: _roleColor(account.role),
            size: 42,
          ),
          title: Text(account.fullName),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _detail('Account ID', account.uid),
                  _detail('Email', account.email),
                  _detail('Role', _roleLabel(account.role)),
                  _detail(
                    'Status',
                    account.isSuspended ? 'Suspended' : 'Active',
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Assigned permissions',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  ...Permission.values
                      .where(
                        (permission) => RBAC.hasPermission(account, permission),
                      )
                      .map(
                        (permission) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.check_circle_outline,
                            color: AppColors.success,
                          ),
                          title: Text(
                            permission.name.replaceAllMapped(
                              RegExp(r'[A-Z]'),
                              (match) => ' ${match[0]!.toLowerCase()}',
                            ),
                          ),
                        ),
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

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),

          const SizedBox(height: 6),

          SelectableText(value),

          const Divider(),
        ],
      ),
    );
  }
}

class _RoleChangeDialog extends StatefulWidget {
  final AppUser account;
  final bool promote;

  const _RoleChangeDialog({required this.account, required this.promote});

  @override
  State<_RoleChangeDialog> createState() => _RoleChangeDialogState();
}

class _RoleChangeDialogState extends State<_RoleChangeDialog> {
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

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    Navigator.pop(context, _reasonController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final promote = widget.promote;

    final color = promote ? AppColors.gold : AppColors.error;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),

      icon: Icon(
        promote ? Icons.admin_panel_settings_outlined : Icons.remove_moderator,
        color: color,
        size: 44,
      ),

      title: Text(
        promote ? 'Appoint administrator?' : 'Revoke administrator?',
        textAlign: TextAlign.center,
        style: AppTheme.editorial(fontSize: 26),
      ),

      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.account.fullName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 6),

                Text(
                  widget.account.email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.sage),
                ),

                const SizedBox(height: 22),

                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        promote ? 'Renter' : 'Administrator',
                        style: const TextStyle(color: AppColors.sage),
                      ),

                      const SizedBox(height: 10),

                      Icon(Icons.arrow_downward, color: color),

                      const SizedBox(height: 10),

                      Text(
                        promote ? 'Administrator' : 'Renter',
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  promote
                      ? 'This account will receive access '
                            'to administrative management tools '
                            'after meeting authentication requirements.'
                      : 'This account will lose administrative '
                            'permissions and return to the renter role.',
                  style: const TextStyle(color: AppColors.sage, height: 1.6),
                ),

                const SizedBox(height: 20),

                TextFormField(
                  controller: _reasonController,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Administrative reason',
                    hintText: 'Explain this role change...',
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
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.gold,
                  value: _confirmed,
                  onChanged: (value) {
                    setState(() {
                      _confirmed = value ?? false;
                    });
                  },
                  title: const Text(
                    'I authorize this role modification '
                    'and understand it will be audited.',
                    style: TextStyle(fontSize: 13),
                  ),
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
            backgroundColor: color,
            foregroundColor: AppColors.background,
          ),
          child: Text(promote ? 'Appoint' : 'Revoke'),
        ),
      ],
    );
  }
}
