import 'package:material_ui/material_ui.dart';

class PremiumTokens {
  PremiumTokens._();

  // Signature colors
  static const midnight = Color(0xFF081F19);
  static const forest = Color(0xFF102E25);
  static const emerald = Color(0xFF176B45);
  static const gold = Color(0xFFC6A15B);
  static const champagne = Color(0xFFE8D5AE);
  static const ivory = Color(0xFFF5F1E8);
  static const sage = Color(0xFFA9BFB1);
  static const terracotta = Color(0xFFB96E55);

  // Supporting colors
  static const border = Color(0xFF29483C);
  static const elevated = Color(0xFF193D31);
  static const success = Color(0xFF55C995);
  static const warning = Color(0xFFE6B85C);
  static const danger = Color(0xFFE57373);

  // Gradients
  static const backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [midnight, forest, midnight],
  );

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [champagne, gold, Color(0xFFA77B35)],
  );

  static const emeraldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF235E46), forest, midnight],
  );

  // Spacing
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  // Border radius
  static const double radiusSmall = 12;
  static const double radiusMedium = 18;
  static const double radiusLarge = 24;
  static const double radiusXL = 32;

  // Responsive breakpoints
  static const double tablet = 600;
  static const double desktop = 900;
  static const double wideDesktop = 1440;

  // Animation durations
  static const fast = Duration(milliseconds: 180);
  static const normal = Duration(milliseconds: 350);
  static const slow = Duration(milliseconds: 600);

  // Shadows
  static const cardShadow = [
    BoxShadow(color: Color(0x33000000), blurRadius: 30, offset: Offset(0, 12)),
  ];

  static const goldGlow = [
    BoxShadow(color: Color(0x30C6A15B), blurRadius: 24, offset: Offset(0, 6)),
  ];
}
