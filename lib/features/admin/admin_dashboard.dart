import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';

import '../../shared/widgets/premium_background.dart';
import '../../shared/widgets/premium_navigation.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/glass_panel.dart';

import 'admin_statistics_panel.dart';
import 'admin_users_screen.dart';
import 'admin_verification_screen.dart';
import 'admin_properties_screen.dart';
import 'admin_audit_logs_screen.dart';
import 'admin_roles_screen.dart';
import 'admin_bookings_screen.dart';

class _AdminModule {
  final String id;
  final String title;
  final String label;
  final String description;
  final IconData icon;
  final Permission? permission;

  const _AdminModule({
    required this.id,
    required this.title,
    required this.label,
    required this.description,
    required this.icon,
    this.permission,
  });
}

class AdminDashboard extends StatefulWidget {
  final AppUser user;

  const AdminDashboard({super.key, required this.user});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String _selectedPage = 'overview';

  bool _loggingOut = false;

  bool get _superAdmin => widget.user.role == UserRole.superAdmin;

  String get _roleTitle =>
      _superAdmin ? 'Super Administrator' : 'Administrator';

  static const _allModules = [
    _AdminModule(
      id: 'overview',
      title: 'Platform Overview',
      label: 'Overview',
      description: 'Your platform management workspace.',
      icon: Icons.dashboard_outlined,
    ),
    _AdminModule(
      id: 'users',
      title: 'User Management',
      label: 'Users',
      description: 'Manage registered renters and property owners.',
      icon: Icons.people_outline,
      permission: Permission.manageUsers,
    ),
    _AdminModule(
      id: 'verification',
      title: 'Owner Verification',
      label: 'Verify',
      description: 'Review property owner verification applications.',
      icon: Icons.verified_user_outlined,
      permission: Permission.verifyOwners,
    ),
    _AdminModule(
      id: 'properties',
      title: 'Property Moderation',
      label: 'Listings',
      description: 'Review and moderate marketplace properties.',
      icon: Icons.apartment_outlined,
      permission: Permission.moderateProperties,
    ),
    _AdminModule(
      id: 'audit',
      title: 'Audit Logs',
      label: 'Audit',
      description: 'Monitor administrative activity and changes.',
      icon: Icons.history,
      permission: Permission.viewAuditLogs,
    ),
    _AdminModule(
      id: 'roles',
      title: 'Role Management',
      label: 'Roles',
      description: 'Manage authorized administrative roles.',
      icon: Icons.security,
      permission: Permission.assignRoles,
    ),
    _AdminModule(
      id: 'profile',
      title: 'Administrator Profile',
      label: 'Profile',
      description: 'Manage your administrative account.',
      icon: Icons.person_outline,
    ),

    _AdminModule(
      id: 'bookings',
      title: 'Booking oversight',
      label: 'Bookings',
      description:
          'Monitor rental applications, reservations '
          'and active tenancies.',
      icon: Icons.assignment_outlined,
      permission: Permission.viewBookings,
    ),
  ];

  List<_AdminModule> get _modules {
    return _allModules.where((module) {
      final permission = module.permission;

      return permission == null || RBAC.hasPermission(widget.user, permission);
    }).toList();
  }

  String get _initials {
    final names = widget.user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((name) => name.isNotEmpty)
        .take(2);

    final initials = names.map((name) => name[0].toUpperCase()).join();

    return initials.isEmpty ? 'A' : initials;
  }

  void _navigate(String page) {
    final allowed = _modules.any((module) => module.id == page);

    if (!allowed) return;

    setState(() => _selectedPage = page);
  }

  Future<void> _logout() async {
    if (_loggingOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          icon: const Icon(Icons.logout, color: AppColors.gold, size: 38),
          title: const Text('Sign out?'),
          content: const Text('You will return to the VRent login portal.'),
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
              child: const Text('Sign out'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    setState(() => _loggingOut = true);

    try {
      await AuthService().logout();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Unable to sign out.')));
    } finally {
      if (mounted) {
        setState(() => _loggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authorized =
        !widget.user.isSuspended &&
        (widget.user.role == UserRole.admin ||
            widget.user.role == UserRole.superAdmin);

    if (!authorized) {
      return Scaffold(
        body: PremiumBackground(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: GlassPanel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 56,
                      color: AppColors.gold,
                    ),
                    const SizedBox(height: 20),
                    Text('Access restricted', style: AppTheme.editorial()),
                    const SizedBox(height: 12),
                    const Text(
                      'An authorized administrative '
                      'account is required.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    PremiumButton(
                      label: 'Sign out',
                      icon: Icons.logout,
                      loading: _loggingOut,
                      onPressed: _loggingOut ? null : _logout,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final modules = _modules;

    final selected = modules.firstWhere(
      (module) => module.id == _selectedPage,
      orElse: () => modules.first,
    );

    final mobileModules = modules
        .where(
          (module) => [
            'overview',
            'users',
            'verification',
            'properties',
            'profile',
          ].contains(module.id),
        )
        .toList();

    final mobileIndex = mobileModules.indexWhere(
      (module) => module.id == selected.id,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        return Scaffold(
          body: PremiumBackground(
            child: SafeArea(
              bottom: false,
              child: desktop
                  ? Row(
                      children: [
                        PremiumSidebar(
                          portal: _superAdmin
                              ? 'Super Admin Portal'
                              : 'Administration',
                          userName: widget.user.fullName,
                          items: modules
                              .map(
                                (module) => PremiumNavItem(
                                  label: module.title,
                                  icon: module.icon,
                                ),
                              )
                              .toList(),
                          selectedIndex: modules.indexOf(selected),
                          onChanged: (index) {
                            _navigate(modules[index].id);
                          },
                          onLogout: _logout,
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: Column(
                            children: [
                              _header(selected, desktop: true),
                              Expanded(child: _buildPage(selected)),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _header(selected, desktop: false),
                        Expanded(child: _buildPage(selected)),
                        PremiumNavigation(
                          items: mobileModules
                              .map(
                                (module) => PremiumNavItem(
                                  label: module.label,
                                  icon: module.icon,
                                ),
                              )
                              .toList(),
                          selectedIndex: mobileIndex < 0 ? 0 : mobileIndex,
                          onChanged: (index) {
                            _navigate(mobileModules[index].id);
                          },
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(_AdminModule selected, {required bool desktop}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 28 : 18,
        vertical: 16,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  desktop ? selected.title : 'VRent.',
                  style: AppTheme.editorial(
                    fontSize: desktop ? 27 : 32,
                    color: desktop ? AppColors.ivory : AppColors.gold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _superAdmin ? 'SUPER ADMIN PORTAL' : 'ADMINISTRATION PORTAL',
                  style: AppTheme.eyebrow(),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: _loggingOut ? null : _logout,
            icon: const Icon(
              Icons.logout_rounded,
              color: Color(0xFFE57373),
              size: 24,
            ),
          ),
          IconButton(
            tooltip: 'Management menu',
            onPressed: _showWorkspaceMenu,
            icon: const Icon(Icons.grid_view_rounded, color: AppColors.gold),
          ),
          const SizedBox(width: 8),
          Material(
            color: AppColors.elevated,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _navigate('profile'),
              child: CircleAvatar(
                radius: 22,
                backgroundColor: Colors.transparent,
                child: Text(
                  _initials,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showWorkspaceMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Management workspace',
                style: AppTheme.editorial(fontSize: 28),
              ),
              const SizedBox(height: 20),
              ..._modules.map(
                (module) => ListTile(
                  leading: Icon(module.icon, color: AppColors.gold),
                  title: Text(module.title),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _navigate(module.id);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPage(_AdminModule module) {
    final permission = module.permission;

    if (permission != null && !RBAC.hasPermission(widget.user, permission)) {
      return const Center(child: Text('Access denied.'));
    }

    switch (module.id) {
      case 'overview':
        return _overview();

      case 'users':
        return AdminUsersScreen(user: widget.user);

      case 'verification':
        return AdminVerificationScreen(user: widget.user);

      case 'properties':
        return AdminPropertiesScreen(user: widget.user);

      case 'bookings':
        return AdminBookingsScreen(user: widget.user);

      case 'audit':
        return AdminAuditLogsScreen(user: widget.user);

      case 'roles':
        return AdminRolesScreen(user: widget.user);

      case 'profile':
        return _profile();

      default:
        return _modulePage(module);
    }
  }

  Widget _pageContainer(List<Widget> children, {double maximumWidth = 1450}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;

        return SingleChildScrollView(
          padding: EdgeInsets.all(wide ? 32 : 18),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maximumWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _overview() {
    return _pageContainer([
      Text('ADMINISTRATION COLLECTION', style: AppTheme.eyebrow()),
      const SizedBox(height: 12),
      Text('Platform overview.', style: AppTheme.editorial(fontSize: 42)),
      const SizedBox(height: 12),
      const Text(
        'Monitor, manage and protect your '
        'VRent rental community.',
        style: TextStyle(color: AppColors.sage, height: 1.6),
      ),
      const SizedBox(height: 26),

      _welcomeBanner(),

      const SizedBox(height: 28),

      _statistics(),

      const SizedBox(height: 28),

      Text('Management workspace', style: AppTheme.editorial(fontSize: 30)),
      const SizedBox(height: 10),
      const Text(
        'Administrative modules available to your role.',
        style: TextStyle(color: AppColors.sage),
      ),
      const SizedBox(height: 20),

      _moduleGrid(),

      const SizedBox(height: 30),

      _securityPanel(),

      const SizedBox(height: 30),
    ]);
  }

  Widget _welcomeBanner() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppColors.emeraldGradient,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              _superAdmin
                  ? Icons.security
                  : Icons.admin_panel_settings_outlined,
              color: AppColors.gold,
              size: 36,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Welcome, ${widget.user.fullName}.',
            style: AppTheme.editorial(fontSize: 32),
          ),
          const SizedBox(height: 12),
          Text(
            _roleTitle,
            style: const TextStyle(
              color: AppColors.champagne,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Your authorized management modules '
            'are available from this workspace.',
            style: TextStyle(color: AppColors.sage, height: 1.6),
          ),
          const SizedBox(height: 20),
          _statusChip(
            'Administrative role',
            AppColors.success,
            Icons.shield_outlined,
          ),
        ],
      ),
    );
  }

  Widget _statistics() {
    return const AdminStatisticsPanel();
  }

  Widget _moduleGrid() {
    final modules = _modules
        .where((module) => module.id != 'overview' && module.id != 'profile')
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 750 ? 2 : 1;

        const spacing = 16.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: modules
              .map(
                (module) => SizedBox(width: width, child: _moduleCard(module)),
              )
              .toList(),
        );
      },
    );
  }

  Widget _moduleCard(_AdminModule module) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _navigate(module.id),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.elevated,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(module.icon, color: AppColors.gold, size: 28),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_outward_rounded,
                    color: AppColors.gold,
                    size: 20,
                  ),
                ],
              ),

              const SizedBox(height: 20),
              Text(module.title, style: AppTheme.editorial(fontSize: 24)),
              const SizedBox(height: 10),
              Text(
                module.description,
                style: const TextStyle(color: AppColors.sage, height: 1.6),
              ),
              const SizedBox(height: 20),

              _statusChip(
                [
                      'users',
                      'verification',
                      'properties',
                      'audit',
                      'roles',
                      'bookings',
                    ].contains(module.id)
                    ? 'Available'
                    : 'Integration pending',
                [
                      'users',
                      'verification',
                      'properties',
                      'audit',
                      'roles',
                      'bookings',
                    ].contains(module.id)
                    ? AppColors.success
                    : AppColors.warning,
                [
                      'users',
                      'verification',
                      'properties',
                      'audit',
                      'roles',
                      'bookings',
                    ].contains(module.id)
                    ? Icons.check_circle_outline
                    : Icons.schedule,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _securityPanel() {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.gold, size: 32),
          const SizedBox(height: 16),
          Text('Access & security', style: AppTheme.editorial(fontSize: 27)),
          const SizedBox(height: 20),
          _securityItem('Role-based navigation', 'Enabled', AppColors.success),
          const Divider(),
          _securityItem(
            'Administrative read access',
            'Requires verification',
            AppColors.warning,
          ),
          const Divider(),
          _securityItem(
            'Administrative audit logging',
            'Available',
            AppColors.success,
          ),
          const Divider(),
          _securityItem(
            'Role management',
            _superAdmin ? 'Available' : 'Restricted',
            _superAdmin ? AppColors.success : AppColors.warning,
          ),
        ],
      ),
    );
  }

  Widget _securityItem(String title, String status, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(title)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              status,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modulePage(_AdminModule module) {
    final permission = module.permission;

    if (permission != null && !RBAC.hasPermission(widget.user, permission)) {
      return const Center(child: Text('Access denied.'));
    }

    return _pageContainer([
      Text('MANAGEMENT WORKSPACE', style: AppTheme.eyebrow()),
      const SizedBox(height: 12),
      Text(module.title, style: AppTheme.editorial(fontSize: 38)),
      const SizedBox(height: 12),
      Text(
        module.description,
        style: const TextStyle(color: AppColors.sage, height: 1.6),
      ),
      const SizedBox(height: 28),
      GlassPanel(
        child: Column(
          children: [
            Container(
              width: 110,
              height: 110,
              decoration: const BoxDecoration(
                gradient: AppColors.emeraldGradient,
                shape: BoxShape.circle,
              ),
              child: Icon(module.icon, color: AppColors.gold, size: 48),
            ),
            const SizedBox(height: 24),
            Text(
              'Workspace prepared.',
              textAlign: TextAlign.center,
              style: AppTheme.editorial(fontSize: 30),
            ),
            const SizedBox(height: 14),
            const Text(
              'This module is awaiting secure '
              'Firebase integration. No administrative '
              'changes can be made yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.sage, height: 1.7),
            ),
            const SizedBox(height: 24),
            PremiumButton(
              label: 'Return to overview',
              icon: Icons.arrow_back_rounded,
              outlined: true,
              onPressed: () => _navigate('overview'),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _profile() {
    return _pageContainer([
      Text('ADMINISTRATIVE ACCOUNT', style: AppTheme.eyebrow()),
      const SizedBox(height: 12),
      Text('Your profile.', style: AppTheme.editorial(fontSize: 40)),

      const SizedBox(height: 20),

      OutlinedButton.icon(
        onPressed: _loggingOut ? null : _logout,
        icon: const Icon(Icons.logout_rounded, color: Color(0xFFE57373)),
        label: const Text(
          'Log out',
          style: TextStyle(
            color: Color(0xFFE57373),
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFFE57373)),
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
      ),
      const SizedBox(height: 26),

      Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          gradient: AppColors.emeraldGradient,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.gold),
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 46,
              backgroundColor: AppColors.elevated,
              child: Text(
                _initials,
                style: AppTheme.editorial(fontSize: 34, color: AppColors.gold),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              widget.user.fullName,
              textAlign: TextAlign.center,
              style: AppTheme.editorial(fontSize: 30),
            ),
            const SizedBox(height: 10),
            Text(
              _roleTitle,
              style: const TextStyle(color: AppColors.champagne),
            ),
            const SizedBox(height: 18),
            _statusChip(
              'Administrative account',
              AppColors.success,
              Icons.shield_outlined,
            ),
          ],
        ),
      ),

      const SizedBox(height: 24),

      GlassPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Account information',
              style: AppTheme.editorial(fontSize: 26),
            ),
            const SizedBox(height: 16),
            _profileItem(
              Icons.person_outline,
              'Full name',
              widget.user.fullName,
            ),
            const Divider(),
            _profileItem(
              Icons.email_outlined,
              'Email address',
              widget.user.email,
            ),
            const Divider(),
            _profileItem(Icons.security, 'Account role', _roleTitle),
            const Divider(),
            _profileItem(
              Icons.check_circle_outline,
              'Account status',
              widget.user.isSuspended ? 'Suspended' : 'Active',
            ),
          ],
        ),
      ),

      const SizedBox(height: 24),

      GlassPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Authorized permissions',
              style: AppTheme.editorial(fontSize: 26),
            ),
            const SizedBox(height: 18),
            ..._modules
                .where((module) => module.permission != null)
                .map(
                  (module) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: AppColors.success,
                    ),
                    title: Text(module.title),
                    subtitle: const Text('Application role permission'),
                  ),
                ),
          ],
        ),
      ),

      const SizedBox(height: 24),

      PremiumButton(
        label: 'Sign out',
        icon: Icons.logout,
        outlined: true,
        loading: _loggingOut,
        onPressed: _loggingOut ? null : _logout,
      ),

      const SizedBox(height: 30),
    ], maximumWidth: 760);
  }

  Widget _profileItem(IconData icon, String title, String value) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.gold),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.sage, fontSize: 12),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(
          color: AppColors.ivory,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
