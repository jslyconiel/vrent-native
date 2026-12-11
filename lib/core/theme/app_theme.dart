import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  // Existing colors — preserved for compatibility.
  static const background = Color(0xFF081F19);
  static const surface = Color(0xFF102E25);
  static const green = Color(0xFF176B45);
  static const gold = Color(0xFFC6A15B);
  static const ivory = Color(0xFFF5F1E8);
  static const sage = Color(0xFFA9BFB1);
  static const border = Color(0xFF29483C);
  static const success = Color(0xFF4CAF80);
  static const error = Color(0xFFE57373);

  // Premium additions.
  static const champagne = Color(0xFFE8D5AE);
  static const elevated = Color(0xFF193D31);
  static const muted = Color(0xFF78958A);
  static const terracotta = Color(0xFFB96E55);
  static const warning = Color(0xFFE6B85C);
  static const black = Color(0xFF04130F);

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [champagne, gold, Color(0xFFA77B35)],
  );

  static const emeraldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF235E46), surface, background],
  );
}

class AppTheme {
  AppTheme._();

  static TextStyle editorial({
    double fontSize = 36,
    Color color = AppColors.ivory,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      height: 1.15,
      letterSpacing: -0.8,
    );
  }

  static TextStyle eyebrow({Color color = AppColors.gold}) {
    return GoogleFonts.manrope(
      color: color,
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 2.4,
    );
  }

  static ThemeData get dark {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark);

    final typography = GoogleFonts.manropeTextTheme(base.textTheme)
        .apply(bodyColor: AppColors.ivory, displayColor: AppColors.ivory);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,

      colorScheme: const ColorScheme.dark(
        primary: AppColors.gold,
        onPrimary: AppColors.background,
        secondary: AppColors.sage,
        onSecondary: AppColors.background,
        tertiary: AppColors.terracotta,
        surface: AppColors.surface,
        onSurface: AppColors.ivory,
        error: AppColors.error,
        outline: AppColors.border,
      ),

      textTheme: typography.copyWith(
        displayLarge: editorial(fontSize: 60),
        displayMedium: editorial(fontSize: 48),
        displaySmall: editorial(fontSize: 36),

        headlineLarge: editorial(fontSize: 32),
        headlineMedium: editorial(fontSize: 28),

        headlineSmall: GoogleFonts.manrope(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: AppColors.ivory,
          letterSpacing: -0.5,
        ),

        titleLarge: GoogleFonts.manrope(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: AppColors.ivory,
        ),

        titleMedium: GoogleFonts.manrope(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.ivory,
        ),

        bodyLarge: GoogleFonts.manrope(
          fontSize: 16,
          height: 1.6,
          color: AppColors.ivory,
        ),

        bodyMedium: GoogleFonts.manrope(
          fontSize: 14,
          height: 1.6,
          color: AppColors.ivory,
        ),

        bodySmall: GoogleFonts.manrope(
          fontSize: 12,
          height: 1.5,
          color: AppColors.sage,
        ),

        labelLarge: GoogleFonts.manrope(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ivory,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 76,
        titleTextStyle: GoogleFonts.manrope(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: AppColors.ivory,
          letterSpacing: -0.6,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.background,
          disabledBackgroundColor: AppColors.border,
          disabledForegroundColor: AppColors.muted,
          minimumSize: const Size(0, 56),
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 18),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.gold,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          side: const BorderSide(color: AppColors.gold),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: GoogleFonts.manrope(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.champagne,
          textStyle: GoogleFonts.manrope(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        labelStyle: GoogleFonts.manrope(color: AppColors.sage, fontSize: 14),
        hintStyle: GoogleFonts.manrope(color: AppColors.muted, fontSize: 14),
        prefixIconColor: AppColors.gold,
        suffixIconColor: AppColors.sage,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 20,
        ),
        border: _inputBorder(AppColors.border),
        enabledBorder: _inputBorder(AppColors.border),
        focusedBorder: _inputBorder(AppColors.gold, width: 1.5),
        errorBorder: _inputBorder(AppColors.error),
        focusedErrorBorder: _inputBorder(AppColors.error, width: 1.5),
        disabledBorder: _inputBorder(AppColors.border),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 76,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => GoogleFonts.manrope(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected)
                ? AppColors.gold
                : AppColors.sage,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? AppColors.gold
                : AppColors.sage,
          ),
        ),
      ),

      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.elevated,
        selectedIconTheme: const IconThemeData(color: AppColors.gold, size: 24),
        unselectedIconTheme: const IconThemeData(
          color: AppColors.sage,
          size: 23,
        ),
        selectedLabelTextStyle: GoogleFonts.manrope(
          color: AppColors.gold,
          fontWeight: FontWeight.w800,
        ),
        unselectedLabelTextStyle: GoogleFonts.manrope(
          color: AppColors.sage,
          fontWeight: FontWeight.w600,
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.elevated,
        disabledColor: AppColors.border,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        labelStyle: GoogleFonts.manrope(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.ivory,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.elevated,
        contentTextStyle: GoogleFonts.manrope(
          color: AppColors.ivory,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),

      dividerColor: AppColors.border,

      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
      ),

      iconTheme: const IconThemeData(color: AppColors.sage),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.gold,
      ),

      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.elevated,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: GoogleFonts.manrope(color: AppColors.ivory, fontSize: 12),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
