import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';

import '../../shared/widgets/premium_background.dart';
import '../../shared/widgets/premium_navigation.dart';
import '../../shared/widgets/premium_empty_state.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/glass_panel.dart';

import 'explore_screen.dart';
import 'renter_bookings_screen.dart';

class RenterDashboard extends StatefulWidget {
  final AppUser user;

  const RenterDashboard({super.key, required this.user});

  @override
  State<RenterDashboard> createState() => _RenterDashboardState();
}

class _RenterDashboardState extends State<RenterDashboard> {
  int _selectedIndex = 0;

  static const _items = [
    PremiumNavItem(
      label: 'Explore',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore,
    ),
    PremiumNavItem(
      label: 'Saved',
      icon: Icons.favorite_border,
      selectedIcon: Icons.favorite,
    ),
    PremiumNavItem(
      label: 'Bookings',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month,
    ),
    PremiumNavItem(
      label: 'Inbox',
      icon: Icons.chat_bubble_outline,
      selectedIcon: Icons.chat_bubble,
    ),
    PremiumNavItem(
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
    ),
  ];

  void _navigate(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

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
          title: Text(
            'Leaving so soon?',
            style: AppTheme.editorial(fontSize: 28),
          ),
          content: const Text(
            'Are you sure you want to sign out of VRent?',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.sage, height: 1.6),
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        final pages = IndexedStack(
          index: _selectedIndex,
          children: [
            ExploreScreen(user: widget.user),

            ExploreScreen(user: widget.user, favoritesOnly: true),

            RenterBookingsScreen(user: widget.user),

            PremiumEmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'Start a conversation.',
              description:
                  'Your conversations with property owners '
                  'will appear here when messaging becomes '
                  'available.',
              actionLabel: 'Explore properties',
              onAction: () => _navigate(0),
            ),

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
                          portal: 'Renter Collection',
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

  Widget _buildHeader(bool desktop) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 32 : 20,
        vertical: 18,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (!desktop) ...[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: AppColors.emeraldGradient,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.gold),
              ),
              child: const Icon(
                Icons.home_work_outlined,
                color: AppColors.gold,
                size: 23,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Text(
                'VRent.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.editorial(
                  fontSize: 25,
                  color: AppColors.champagne,
                ),
              ),
            ),
          ] else
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('RENTER COLLECTION', style: AppTheme.eyebrow()),

                  const SizedBox(height: 6),

                  Text(
                    _items[_selectedIndex].label,
                    style: AppTheme.editorial(fontSize: 28),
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

          const SizedBox(width: 12),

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
                    _initials(),
                    style: const TextStyle(
                      color: AppColors.champagne,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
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

  String _initials() {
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
                    'Notification management will be '
                    'available in a future update.',
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfile() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('YOUR PERSONAL SPACE', style: AppTheme.eyebrow()),

              const SizedBox(height: 12),

              Text('Your membership.', style: AppTheme.editorial(fontSize: 38)),

              const SizedBox(height: 10),

              const Text(
                'Manage your personal VRent experience.',
                style: TextStyle(color: AppColors.sage),
              ),

              const SizedBox(height: 28),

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
                      Icons.mail_outline,
                      'Email address',
                      widget.user.email,
                    ),

                    const Divider(),

                    _profileTile(Icons.key_outlined, 'Account type', 'Renter'),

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

              Text('Your activity', style: AppTheme.editorial(fontSize: 26)),

              const SizedBox(height: 16),

              GlassPanel(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    _actionTile(
                      Icons.favorite_border,
                      'Saved properties',
                      'Revisit your favorite spaces',
                      () => _navigate(1),
                    ),

                    const Divider(),

                    _actionTile(
                      Icons.calendar_month_outlined,
                      'My bookings',
                      'View your rental activity',
                      () => _navigate(2),
                    ),

                    const Divider(),

                    _actionTile(
                      Icons.chat_bubble_outline,
                      'Messages',
                      'Connect with property owners',
                      () => _navigate(3),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              PremiumButton(
                label: 'Sign out',
                icon: Icons.logout_rounded,
                outlined: true,
                onPressed: _logout,
              ),

              const SizedBox(height: 24),

              Text(
                'VRENT · THE LIVING COLLECTION',
                textAlign: TextAlign.center,
                style: AppTheme.eyebrow(color: AppColors.muted),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _membershipCard() {
    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: AppColors.emeraldGradient,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.65)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 30,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'VRent.',
                style: AppTheme.editorial(fontSize: 30, color: AppColors.gold),
              ),

              const Spacer(),

              const Icon(
                Icons.workspace_premium_outlined,
                color: AppColors.gold,
                size: 34,
              ),
            ],
          ),

          const SizedBox(height: 32),

          CircleAvatar(
            radius: 34,
            backgroundColor: AppColors.elevated,
            child: Text(
              _initials(),
              style: AppTheme.editorial(
                fontSize: 26,
                color: AppColors.champagne,
              ),
            ),
          ),

          const SizedBox(height: 18),

          Text(widget.user.fullName, style: AppTheme.editorial(fontSize: 30)),

          const SizedBox(height: 8),

          Text('RENTER MEMBERSHIP', style: AppTheme.eyebrow()),

          const SizedBox(height: 24),

          const Divider(),

          const SizedBox(height: 12),

          const Text(
            'Discover. Connect. Belong.',
            style: TextStyle(
              color: AppColors.champagne,
              fontSize: 12,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileTile(IconData icon, String title, String subtitle) {
    return ListTile(
      leading: Icon(icon, color: AppColors.gold),
      title: Text(
        title,
        style: const TextStyle(color: AppColors.sage, fontSize: 12),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          color: AppColors.ivory,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _actionTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.gold),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.sage, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.gold),
    );
  }
}
