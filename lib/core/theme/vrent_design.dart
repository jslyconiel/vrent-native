import 'package:material_ui/material_ui.dart';

abstract final class VRentDesign {
  // Brand colors
  static const midnight = Color(0xFF081F19);
  static const forest = Color(0xFF102E25);
  static const emerald = Color(0xFF176B45);
  static const gold = Color(0xFFC6A15B);
  static const champagne = Color(0xFFE8D5AE);
  static const ivory = Color(0xFFF5F1E8);
  static const sage = Color(0xFFA9BFB1);
  static const elevated = Color(0xFF193D31);
  static const border = Color(0xFF29483C);

  // Semantic colors
  static const success = Color(0xFF55C995);
  static const warning = Color(0xFFE6B85C);
  static const danger = Color(0xFFE57373);
  static const information = Color(0xFF82B9E8);

  // Spacing system
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double space2xl = 32;
  static const double space3xl = 48;

  // Corner radius
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 24;

  // Responsive layout
  static const double tabletBreakpoint = 600;
  static const double desktopBreakpoint = 1024;
  static const double maxContentWidth = 1440;
  static const double minimumTouchTarget = 48;

  // Animation
  static const fastAnimation = Duration(milliseconds: 150);
  static const normalAnimation = Duration(milliseconds: 250);
  static const slowAnimation = Duration(milliseconds: 350);

  static bool isMobile(double width) => width < tabletBreakpoint;

  static bool isTablet(double width) =>
      width >= tabletBreakpoint && width < desktopBreakpoint;

  static bool isDesktop(double width) => width >= desktopBreakpoint;

  static double horizontalPadding(double width) {
    if (isDesktop(width)) return 32;
    if (isTablet(width)) return 24;
    return 16;
  }

  static int propertyColumns(double width) {
    if (width >= 1440) return 4;
    if (width >= 1024) return 3;
    if (width >= 600) return 2;
    return 1;
  }

  static const headingStyle = TextStyle(
    color: ivory,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static const sectionStyle = TextStyle(
    color: ivory,
    fontSize: 20,
    fontWeight: FontWeight.w600,
  );

  static const bodyStyle = TextStyle(color: ivory, fontSize: 14, height: 1.5);

  static const captionStyle = TextStyle(color: sage, fontSize: 12, height: 1.4);

  static const eyebrowStyle = TextStyle(
    color: gold,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 2,
  );

  static const priceStyle = TextStyle(
    color: champagne,
    fontSize: 24,
    fontWeight: FontWeight.w700,
  );

  static BoxDecoration panelDecoration({bool highlighted = false}) {
    return BoxDecoration(
      color: elevated,
      borderRadius: BorderRadius.circular(radiusLg),
      border: Border.all(color: highlighted ? gold : border),
    );
  }
}
