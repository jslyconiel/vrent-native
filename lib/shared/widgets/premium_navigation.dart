import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

class PremiumNavItem {
  final String label;
  final IconData icon;
  final IconData? selectedIcon;

  const PremiumNavItem({
    required this.label,
    required this.icon,
    this.selectedIcon,
  });
}

class PremiumNavigation extends StatelessWidget {
  final List<PremiumNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const PremiumNavigation({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Material(
            color: Colors.transparent,
            child: Row(
              children: List.generate(
                items.length,
                (index) => Expanded(child: _destination(index)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _destination(int index) {
    final item = items[index];
    final selected = index == selectedIndex;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onChanged(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: selected ? AppColors.elevated : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selected ? item.selectedIcon ?? item.icon : item.icon,
                  color: selected ? AppColors.gold : AppColors.sage,
                  size: 23,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: selected ? AppColors.gold : AppColors.sage,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PremiumSidebar extends StatelessWidget {
  final String portal;
  final String userName;
  final List<PremiumNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final VoidCallback onLogout;

  const PremiumSidebar({
    super.key,
    required this.portal,
    required this.userName,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: SizedBox(
        width: 260,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'VRent.',
                    style: AppTheme.editorial(
                      fontSize: 40,
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(portal.toUpperCase(), style: AppTheme.eyebrow()),
                ],
              ),
            ),

            const Divider(),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'WORKSPACE',
                      style: AppTheme.eyebrow(color: AppColors.muted),
                    ),
                  ),

                  ...List.generate(items.length, (index) => _item(index)),
                ],
              ),
            ),

            const Divider(),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.elevated,
                        child: Icon(
                          Icons.person_outline,
                          color: AppColors.gold,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          userName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onLogout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(int index) {
    final item = items[index];
    final selected = selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? AppColors.elevated : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => onChanged(index),
          selected: selected,
          selectedColor: AppColors.gold,
          leading: Icon(
            selected ? item.selectedIcon ?? item.icon : item.icon,
            color: selected ? AppColors.gold : AppColors.sage,
          ),
          title: Text(
            item.label,
            style: TextStyle(
              color: selected ? AppColors.gold : AppColors.sage,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              fontSize: 14,
            ),
          ),
          trailing: selected
              ? const Icon(Icons.chevron_right, color: AppColors.gold, size: 18)
              : null,
        ),
      ),
    );
  }
}
