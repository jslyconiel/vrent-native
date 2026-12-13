import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';

import '../../shared/widgets/premium_background.dart';
import '../../shared/widgets/premium_navigation.dart';
import '../../shared/widgets/premium_empty_state.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/glass_panel.dart';

import 'owner_overview_screen.dart';
import 'owner_applicants_screen.dart';
import 'owner_properties_screen.dart';

class OwnerDashboard extends StatefulWidget {
  final AppUser user;

  const OwnerDashboard({super.key, required this.user});

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  int _selectedIndex = 0;

  static const _items = [
    PremiumNavItem(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    PremiumNavItem(
      label: 'Properties',
      icon: Icons.apartment_outlined,
      selectedIcon: Icons.apartment_rounded,
    ),
    PremiumNavItem(
      label: 'Applicants',
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
    ),
    PremiumNavItem(
      label: 'Inbox',
      icon: Icons.chat_bubble_outline,
      selectedIcon: Icons.chat_bubble_rounded,
    ),
    PremiumNavItem(
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  void _navigate(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  String get _initials {
    final names = widget.user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((name) => name.isNotEmpty)
        .toList();

    if (names.isEmpty) return 'V';

    if (names.length == 1) {
      return names.first[0].toUpperCase();
    }

    return (names.first[0] + names.last[0]).toUpperCase();
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          icon: const Icon(
            Icons.logout_rounded,
            color: AppColors.gold,
            size: 40,
          ),
          title: Text('Sign out?', style: AppTheme.editorial(fontSize: 28)),
          content: const Text(
            'Are you sure you want to sign out '
            'of your owner workspace?',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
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

    try {
      await AuthService().logout();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Unable to sign out.')));
    }
  }

  // ==========================================
  // MAIN DASHBOARD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        final pages = IndexedStack(
          index: _selectedIndex,
          children: [
            // INDEX 0 — DASHBOARD
            OwnerOverviewScreen(
              user: widget.user,
              onProperties: () => _navigate(1),
              onApplicants: () => _navigate(2),
              onMessages: () => _navigate(3),
            ),

            // INDEX 1 — PROPERTIES
            OwnerPropertiesScreen(user: widget.user),

            // INDEX 2 — APPLICANTS
            OwnerApplicantsScreen(user: widget.user),

            // INDEX 3 — INBOX
            PremiumEmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'Your conversations.',
              description:
                  'Real-time renter conversations '
                  'will be available in the messaging phase.',
              actionLabel: 'Return to dashboard',
              onAction: () => _navigate(0),
            ),

            // INDEX 4 — PROFILE
            _buildProfile(),
          ],
        );

        return Scaffold(
          body: PremiumBackground(
            child: SafeArea(
              bottom: false,
              child: desktop
                  ? Row(
                      children: [
                        PremiumSidebar(
                          portal: 'Partner Collection',
                          userName: widget.user.fullName,
                          items: _items,
                          selectedIndex: _selectedIndex,
                          onChanged: _navigate,
                          onLogout: () => _logout(),
                        ),

                        const VerticalDivider(width: 1),

                        Expanded(
                          child: Column(
                            children: [
                              _buildHeader(true),
                              Expanded(child: pages),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _buildHeader(false),
                        Expanded(child: pages),
                      ],
                    ),
            ),
          ),

          bottomNavigationBar: desktop
              ? null
              : PremiumNavigation(
                  items: _items,
                  selectedIndex: _selectedIndex,
                  onChanged: _navigate,
                ),
        );
      },
    );
  }

  // ==========================================
  // DASHBOARD HEADER
  // ==========================================

  Widget _buildHeader(bool desktop) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 32 : 18,
        vertical: 16,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (!desktop) ...[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: AppColors.emeraldGradient,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.gold),
              ),
              child: const Icon(Icons.business_outlined, color: AppColors.gold),
            ),

            const SizedBox(width: 12),
          ],

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  desktop ? 'PARTNER COLLECTION' : 'OWNER PORTAL',
                  style: AppTheme.eyebrow(),
                ),

                const SizedBox(height: 5),

                Text(
                  desktop ? _items[_selectedIndex].label : 'VRent.',
                  style: AppTheme.editorial(
                    fontSize: desktop ? 28 : 25,
                    color: AppColors.champagne,
                  ),
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Log out',
            onPressed: _logout,
            icon: const Icon(
              Icons.logout_rounded,
              color: Color(0xFFE57373),
              size: 24,
            ),
          ),

          IconButton(
            tooltip: 'Notifications',
            onPressed: _showNotifications,
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: AppColors.gold,
              size: 27,
            ),
          ),

          const SizedBox(width: 10),

          Material(
            color: AppColors.elevated,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _navigate(4),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Text(
                    _initials,
                    style: const TextStyle(
                      color: AppColors.champagne,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // NOTIFICATIONS
  // ==========================================

  void _showNotifications() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) {
        return const SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: PremiumEmptyState(
                icon: Icons.notifications_none,
                title: 'Notifications',
                description:
                    'Owner notifications will be '
                    'connected in a future phase.',
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // OWNER PROFILE
  // ==========================================

  Widget _buildProfile() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('YOUR BUSINESS ACCOUNT', style: AppTheme.eyebrow()),

              const SizedBox(height: 12),

              Text('Partner profile.', style: AppTheme.editorial(fontSize: 38)),

              const SizedBox(height: 24),

              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(
                  Icons.logout_rounded,
                  color: Color(0xFFE57373),
                ),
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
              const SizedBox(height: 20),
              _membershipCard(),

              const SizedBox(height: 28),

              Text(
                'Account information',
                style: AppTheme.editorial(fontSize: 26),
              ),

              const SizedBox(height: 16),

              GlassPanel(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    _profileTile(
                      Icons.person_outline,
                      'Full name',
                      widget.user.fullName,
                    ),

                    const Divider(),

                    _profileTile(
                      Icons.email_outlined,
                      'Email address',
                      widget.user.email,
                    ),

                    const Divider(),

                    _profileTile(
                      Icons.business_outlined,
                      'Account type',
                      'Property owner',
                    ),

                    const Divider(),

                    _profileTile(
                      Icons.verified_user_outlined,
                      'Verification',
                      widget.user.isVerified
                          ? 'Verified'
                          : 'Pending verification',
                    ),

                    const Divider(),

                    _profileTile(
                      Icons.shield_outlined,
                      'Account status',
                      widget.user.isSuspended ? 'Restricted' : 'Active',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              Text(
                'Business workspace',
                style: AppTheme.editorial(fontSize: 26),
              ),

              const SizedBox(height: 16),

              GlassPanel(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    _actionTile(
                      Icons.apartment_outlined,
                      'Manage properties',
                      () => _navigate(1),
                    ),

                    const Divider(),

                    _actionTile(
                      Icons.assignment_outlined,
                      'Manage applicants',
                      () => _navigate(2),
                    ),

                    const Divider(),

                    _actionTile(
                      Icons.chat_bubble_outline,
                      'Messages',
                      () => _navigate(3),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              PremiumButton(
                label: 'Sign out',
                icon: Icons.logout_rounded,
                outlined: true,
                onPressed: _logout,
              ),

              const SizedBox(height: 30),

              Text(
                'VRENT · PARTNER COLLECTION',
                textAlign: TextAlign.center,
                style: AppTheme.eyebrow(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // MEMBERSHIP CARD
  // ==========================================

  Widget _membershipCard() {
    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: AppColors.emeraldGradient,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'VRent Partners.',
                style: AppTheme.editorial(fontSize: 27, color: AppColors.gold),
              ),

              const Spacer(),

              const Icon(
                Icons.workspace_premium_outlined,
                color: AppColors.gold,
                size: 32,
              ),
            ],
          ),

          const SizedBox(height: 28),

          CircleAvatar(
            radius: 34,
            backgroundColor: AppColors.elevated,
            child: Text(
              _initials,
              style: AppTheme.editorial(
                fontSize: 26,
                color: AppColors.champagne,
              ),
            ),
          ),

          const SizedBox(height: 18),

          Text(widget.user.fullName, style: AppTheme.editorial(fontSize: 30)),

          const SizedBox(height: 8),

          Text('PROPERTY PARTNER', style: AppTheme.eyebrow()),

          const SizedBox(height: 20),

          const Divider(),

          const SizedBox(height: 12),

          Row(
            children: [
              Icon(
                widget.user.isVerified
                    ? Icons.verified_rounded
                    : Icons.pending_outlined,
                color: widget.user.isVerified
                    ? AppColors.success
                    : AppColors.warning,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  widget.user.isVerified
                      ? 'Verified partner'
                      : 'Verification pending',
                  style: TextStyle(
                    color: widget.user.isVerified
                        ? AppColors.success
                        : AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PROFILE INFORMATION TILE
  // ==========================================

  Widget _profileTile(IconData icon, String title, String value) {
    return ListTile(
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
          fontSize: 15,
        ),
      ),
    );
  }

  // ==========================================
  // PROFILE ACTION TILE
  // ==========================================

  Widget _actionTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.gold),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.gold),
    );
  }
}
