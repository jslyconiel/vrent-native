import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentDashboardDestination {
  const VRentDashboardDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class VRentAdaptiveDashboard extends StatelessWidget {
  const VRentAdaptiveDashboard({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.pages,
    this.appBar,
  }) : assert(destinations.length == pages.length),
       assert(destinations.length >= 2),
       assert(selectedIndex >= 0),
       assert(selectedIndex < pages.length);

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<VRentDashboardDestination> destinations;
  final List<Widget> pages;
  final PreferredSizeWidget? appBar;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = width >= VRentDesign.tabletBreakpoint;
        final extended = width >= VRentDesign.desktopBreakpoint;

        return Scaffold(
          backgroundColor: VRentDesign.midnight,
          appBar: appBar,
          body: SafeArea(
            child: Row(
              children: [
                if (wide) ...[
                  NavigationRail(
                    backgroundColor: VRentDesign.forest,
                    extended: extended,
                    selectedIndex: selectedIndex,
                    onDestinationSelected: onDestinationSelected,
                    useIndicator: true,
                    indicatorColor: VRentDesign.elevated,
                    labelType: extended
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.selected,
                    selectedIconTheme: const IconThemeData(
                      color: VRentDesign.gold,
                    ),
                    unselectedIconTheme: const IconThemeData(
                      color: VRentDesign.sage,
                    ),
                    selectedLabelTextStyle: const TextStyle(
                      color: VRentDesign.gold,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelTextStyle: const TextStyle(
                      color: VRentDesign.sage,
                    ),
                    destinations: [
                      for (final item in destinations)
                        NavigationRailDestination(
                          icon: Icon(item.icon),
                          selectedIcon: Icon(item.selectedIcon),
                          label: Text(item.label),
                        ),
                    ],
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: VRentDesign.border,
                  ),
                ],
                Expanded(
                  child: IndexedStack(index: selectedIndex, children: pages),
                ),
              ],
            ),
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  backgroundColor: VRentDesign.forest,
                  indicatorColor: VRentDesign.elevated,
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onDestinationSelected,
                  destinations: [
                    for (final item in destinations)
                      NavigationDestination(
                        icon: Icon(item.icon, color: VRentDesign.sage),
                        selectedIcon: Icon(
                          item.selectedIcon,
                          color: VRentDesign.gold,
                        ),
                        label: item.label,
                      ),
                  ],
                ),
        );
      },
    );
  }
}
