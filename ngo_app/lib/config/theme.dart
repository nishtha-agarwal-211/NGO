import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// App-wide theme configuration for Shree Shyam Seva Samiti.
///
/// Premium NGO visual design — jewel-toned deep indigo primary with muted gold
/// accents, emerald for success/status, and slate blue for informational context.
/// Adaptively layered surfaces with full light/dark mode support.
class AppTheme {
  AppTheme._();

  // ─── Primary (Deep Indigo) ──────────────────────────────────────
  static const Color primaryColor = Color(0xFF1B1F5C);      // Deep Indigo
  static const Color primaryLight = Color(0xFF3438A0);       // Bright Indigo
  static const Color primaryDark = Color(0xFF0E1138);        // Near-Navy
  static const Color primaryContainer = Color(0xFFECEDF8);   // Lavender Mist

  // Dark mode primary variants
  static const Color darkPrimary = Color(0xFF7B7FC4);        // Soft Indigo
  static const Color darkPrimaryLight = Color(0xFFA5A8E0);   // Light Indigo
  static const Color darkPrimaryContainer = Color(0xFF1E2048); // Deep Indigo Fill

  static const Color onPrimary = Color(0xFFFFFFFF);

  // ─── Secondary (Muted Gold) ─────────────────────────────────────
  static const Color secondaryColor = Color(0xFFB8920B);     // Antique Gold
  static const Color secondaryLight = Color(0xFFCCA830);      // Soft Gold
  static const Color secondaryDark = Color(0xFF7D6307);       // Deep Gold — WCAG AA with white (5.74:1)
  static const Color secondaryContainer = Color(0xFFFAF5E4); // Cream Gold

  // Dark mode secondary variants
  static const Color darkSecondary = Color(0xFFD4B655);      // Warm Muted Gold
  static const Color darkSecondaryContainer = Color(0xFF2A2308); // Deep Amber
  static const Color onSecondaryDark = Color(0xFF1A1600);    // Dark text on gold

  static const Color onSecondary = Color(0xFFFFFFFF);        // White (on secondaryDark)

  // ─── Tertiary (Emerald — Success/Status ONLY) ───────────────────
  static const Color tertiaryColor = Color(0xFF1A7D52);      // Emerald
  static const Color tertiaryContainer = Color(0xFFE4F5ED);  // Mint

  // Dark mode tertiary
  static const Color darkTertiary = Color(0xFF3EBD84);       // Soft Emerald
  static const Color darkTertiaryContainer = Color(0xFF0D2E1E); // Deep Green

  // ─── Info Accent (Slate Blue — Informational) ───────────────────
  static const Color infoAccent = Color(0xFF3D6B8A);         // Deep Slate Blue
  static const Color infoAccentContainer = Color(0xFFE8F0F5); // Mist Blue

  // Dark mode info accent
  static const Color darkInfoAccent = Color(0xFF6BA3C7);     // Soft Slate Blue
  static const Color darkInfoAccentContainer = Color(0xFF162A38); // Deep Slate Fill

  // ─── Semantic Colors ────────────────────────────────────────────
  static const Color errorColor = Color(0xFFC62828);         // Deep Red
  static const Color warningColor = Color(0xFFE58A00);       // Amber Warning
  static const Color successColor = Color(0xFF1A7D52);       // = tertiary

  // Dark mode semantic
  static const Color darkErrorColor = Color(0xFFEF5350);     // Soft Red
  static const Color darkWarningColor = Color(0xFFFFB74D);   // Light Amber

  // ─── Special Purpose Colors ─────────────────────────────────────
  static const Color anniversaryColor = Color(0xFF9E4B6C);   // Muted Rose
  static const Color videoIndicatorColor = Color(0xFFCC0000); // Video Red
  static const Color statusActiveColor = Color(0xFF8B1A4A);  // Active Status
  static const Color darkStatusActiveColor = Color(0xFFE582A7); // Active Status (Dark mode AA contrast)
  static const Color whatsappBrand = Color(0xFF25D366);      // WhatsApp Green
  static const Color textOnGradient = Colors.white;          // Text on dark gradients

  // ─── Phase 3 Complete: Legacy aliases removed ──────────────────
  // accentColor, warmGradient, accentGradient aliases have been
  // decomposed into infoAccent, secondary, primary, goldGradient
  // per the design plan audit.

  // ─── Light Mode Surface Tokens ──────────────────────────────────
  static const Color surfaceColor = Color(0xFFFFFFFF);
  static const Color cardColor = Color(0xFFFFFFFF);
  static const Color scaffoldBg = Color(0xFFF5F5F9);        // Cool Neutral
  static const Color dividerColor = Color(0xFFE0E2ED);      // Cool Border
  static const Color borderSubtle = Color(0xFFE0E2ED);

  // ─── Dark Mode Surface Tokens ───────────────────────────────────
  static const Color darkScaffoldBg = Color(0xFF090A14);     // Near-Black Blue
  static const Color darkSurface = Color(0xFF12142A);        // Dark Indigo
  static const Color darkCard = Color(0xFF1A1D36);           // Dark Card
  static const Color darkElevatedCard = Color(0xFF22264A);   // Elevated Card
  static const Color darkBorderSubtle = Color(0xFF2D3052);   // Dark Border

  // ─── Light Mode Text Colors ─────────────────────────────────────
  static const Color textPrimary = Color(0xFF0F1226);        // Near-Black
  static const Color textSecondary = Color(0xFF4A4D6B);      // Muted Slate
  static const Color textHint = Color(0xFF8E90A8);           // Light Slate
  static const Color textOnPrimary = Colors.white;
  static const Color textOnSecondary = Colors.white;         // on secondaryDark

  // ─── Dark Mode Text Colors ──────────────────────────────────────
  static const Color darkTextPrimary = Color(0xFFF0F1F8);    // Off-White
  static const Color darkTextSecondary = Color(0xFF9496B8);  // Soft Lavender
  static const Color darkTextHint = Color(0xFF5C5F7E);       // Dim Lavender

  // ─── Gradients ──────────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1B1F5C), Color(0xFF2A2F8A), Color(0xFF1A3B8E)],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8A6D08), Color(0xFF7D6307)],
  );

  static const LinearGradient darkPrimaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0E1138), Color(0xFF181D50), Color(0xFF12254A)],
  );

  // ─── Shadows ────────────────────────────────────────────────────
  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: primaryColor.withValues(alpha: 0.04),
      blurRadius: 16,
      offset: const Offset(0, 4),
      spreadRadius: 0,
    ),
  ];

  static List<BoxShadow> get elevatedShadow => [
    BoxShadow(
      color: primaryColor.withValues(alpha: 0.06),
      blurRadius: 24,
      offset: const Offset(0, 8),
      spreadRadius: 0,
    ),
  ];

  static List<BoxShadow> get goldGlow => [
    BoxShadow(
      color: secondaryColor.withValues(alpha: 0.25),
      blurRadius: 12,
      spreadRadius: 0,
    ),
  ];

  static List<BoxShadow> get darkCardShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.35),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get darkElevatedShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.45),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> get darkGoldGlow => [
    BoxShadow(
      color: secondaryColor.withValues(alpha: 0.15),
      blurRadius: 12,
      spreadRadius: 0,
    ),
  ];

  // ─── Border Radius Tokens (Preserved Strict Hierarchy) ──────────
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;
  static const double radiusXLarge = 24.0;

  // ─── Spacing Tokens ─────────────────────────────────────────────
  static const double spacingXS = 4.0;
  static const double spacingSM = 8.0;
  static const double spacingMD = 16.0;
  static const double spacingLG = 24.0;
  static const double spacingXL = 32.0;
  static const double spacingXXL = 48.0;

  // ─── Shimmer Helpers ────────────────────────────────────────────

  /// Base color for shimmer loading placeholders (theme-aware).
  static Color shimmerBase(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1E2048)  // darkPrimaryContainer-ish
        : const Color(0xFFE0E2ED); // borderSubtle
  }

  /// Highlight color for shimmer loading placeholders (theme-aware).
  static Color shimmerHighlight(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF2D3052)  // darkBorderSubtle
        : const Color(0xFFF0F1F8); // near-white
  }

  // ─── Adaptive Helpers & Surfaces ────────────────────────────────

  /// Adaptive Card Decoration that respects existing radius hierarchy.
  static BoxDecoration adaptiveCardDecoration(
    BuildContext context, {
    double radius = radiusLarge,
    Color? borderColor,
    List<BoxShadow>? boxShadow,
    Gradient? gradient,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: isDark ? darkCard : cardColor,
      gradient: gradient,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ??
            (isDark
                ? darkBorderSubtle
                : primaryColor.withValues(alpha: 0.06)),
        width: 1,
      ),
      boxShadow: boxShadow ?? adaptiveCardShadow(context),
    );
  }

  /// Elevated card decoration for cards needing more prominence.
  static BoxDecoration adaptiveElevatedCardDecoration(
    BuildContext context, {
    double radius = radiusLarge,
    Gradient? gradient,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: isDark ? darkElevatedCard : cardColor,
      gradient: gradient,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark
            ? darkBorderSubtle
            : primaryColor.withValues(alpha: 0.06),
        width: 1,
      ),
      boxShadow: isDark ? darkElevatedShadow : elevatedShadow,
    );
  }

  /// Lightweight, low-overhead frosted glass decoration (safe for low-end mobile hardware).
  static BoxDecoration glassDecoration(
    BuildContext context, {
    double radius = radiusLarge,
    Color? customTint,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: customTint ??
          (isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.white.withValues(alpha: 0.85)),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.6),
        width: 1,
      ),
    );
  }

  static List<BoxShadow> adaptiveCardShadow(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? darkCardShadow : cardShadow;
  }

  static List<BoxShadow> adaptiveElevatedShadow(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? darkElevatedShadow : elevatedShadow;
  }

  static List<BoxShadow> adaptiveGoldGlow(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? darkGoldGlow : goldGlow;
  }

  // ─── Dynamic Color Accessors ────────────────────────────────────

  static Color dynamicCardColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkCard : cardColor;
  }

  static Color dynamicSurfaceColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkSurface : surfaceColor;
  }

  static Color dynamicTextPrimary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkTextPrimary : textPrimary;
  }

  static Color dynamicTextSecondary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkTextSecondary : textSecondary;
  }

  static Color dynamicTextHint(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkTextHint : textHint;
  }

  static Color dynamicBorder(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkBorderSubtle : borderSubtle;
  }

  static Color dynamicPrimary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkPrimary : primaryColor;
  }

  static Color dynamicSecondary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkSecondary : secondaryColor;
  }

  static Color dynamicInfoAccent(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkInfoAccent : infoAccent;
  }

  static Color dynamicInfoAccentContainer(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkInfoAccentContainer
        : infoAccentContainer;
  }

  static Color dynamicTertiary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkTertiary : tertiaryColor;
  }

  static Color dynamicError(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkErrorColor : errorColor;
  }

  static Color dynamicWarning(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? darkWarningColor : warningColor;
  }

  static Color dynamicStatusActive(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkStatusActiveColor
        : statusActiveColor;
  }

  static LinearGradient dynamicPrimaryGradient(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkPrimaryGradient
        : primaryGradient;
  }

  // ─── Light Theme ────────────────────────────────────────────────
  static ThemeData get lightTheme {
    final textTheme = GoogleFonts.interTextTheme();

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.light,
        primary: primaryColor,
        onPrimary: onPrimary,
        primaryContainer: primaryContainer,
        secondary: secondaryColor,
        onSecondary: onSecondary,
        secondaryContainer: secondaryContainer,
        tertiary: tertiaryColor,
        tertiaryContainer: tertiaryContainer,
        error: errorColor,
        surface: surfaceColor,
        onSurface: textPrimary,
        outline: borderSubtle,
      ),
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme.copyWith(
        displayLarge: textTheme.displayLarge?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.6,
        ),
        headlineLarge: textTheme.headlineLarge?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.4,
        ),
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: -0.3,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        titleSmall: textTheme.titleSmall?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        bodyLarge: textTheme.bodyLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: textPrimary,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: textSecondary,
        ),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: textHint,
        ),
        labelLarge: textTheme.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: textPrimary,
        ),
        labelMedium: textTheme.labelMedium?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textSecondary,
        ),
        labelSmall: textTheme.labelSmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textHint,
        ),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: scaffoldBg,
        foregroundColor: textPrimary,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.3,
        ),
        iconTheme: const IconThemeData(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          side: BorderSide(
            color: primaryColor.withValues(alpha: 0.06),
            width: 1,
          ),
        ),
        color: cardColor,
        margin: const EdgeInsets.symmetric(horizontal: spacingMD, vertical: spacingSM),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          side: const BorderSide(color: primaryColor, width: 1.5),
          textStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: secondaryDark,   // WCAG AA with white (5.74:1)
        foregroundColor: Colors.white,
        elevation: 4,
        highlightElevation: 6,
        shape: StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: primaryContainer.withValues(alpha: 0.3),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: primaryColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: errorColor),
        ),
        labelStyle: GoogleFonts.inter(color: textSecondary),
        hintStyle: GoogleFonts.inter(color: textHint),
        floatingLabelStyle: GoogleFonts.inter(color: primaryColor),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: cardColor,
        selectedItemColor: primaryColor,
        unselectedItemColor: textHint,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w400),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        indicatorColor: primaryColor.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: primaryColor,
            );
          }
          return GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: textHint,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryColor, size: 24);
          }
          return const IconThemeData(color: textHint, size: 24);
        }),
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: primaryContainer,
        labelStyle: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: primaryColor,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),
      dividerTheme: const DividerThemeData(
        color: dividerColor,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXLarge),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceColor,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        dragHandleColor: textHint,
        dragHandleSize: const Size(40, 4),
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
        ),
      ),
    );
  }

  // ─── Dark Theme ─────────────────────────────────────────────────
  static ThemeData get darkTheme {
    final baseDark = ThemeData.dark();
    final textTheme = GoogleFonts.interTextTheme(baseDark.textTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.dark,
        primary: darkPrimary,
        onPrimary: Colors.white,
        primaryContainer: darkPrimaryContainer,
        secondary: darkSecondary,
        onSecondary: onSecondaryDark,
        secondaryContainer: darkSecondaryContainer,
        tertiary: darkTertiary,
        tertiaryContainer: darkTertiaryContainer,
        error: darkErrorColor,
        surface: darkSurface,
        onSurface: darkTextPrimary,
        outline: darkBorderSubtle,
      ),
      scaffoldBackgroundColor: darkScaffoldBg,
      textTheme: textTheme.copyWith(
        displayLarge: textTheme.displayLarge?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
          letterSpacing: -0.6,
        ),
        headlineLarge: textTheme.headlineLarge?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
          letterSpacing: -0.4,
        ),
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: darkTextPrimary,
          letterSpacing: -0.3,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: darkTextPrimary,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: darkTextPrimary,
        ),
        titleSmall: textTheme.titleSmall?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: darkTextPrimary,
        ),
        bodyLarge: textTheme.bodyLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: darkTextPrimary,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: darkTextSecondary,
        ),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: darkTextHint,
        ),
        labelLarge: textTheme.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: darkTextPrimary,
        ),
        labelMedium: textTheme.labelMedium?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: darkTextSecondary,
        ),
        labelSmall: textTheme.labelSmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: darkTextHint,
        ),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: darkScaffoldBg,
        foregroundColor: darkTextPrimary,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
          letterSpacing: -0.3,
        ),
        iconTheme: const IconThemeData(color: darkTextPrimary),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          side: const BorderSide(color: darkBorderSubtle, width: 1),
        ),
        color: darkCard,
        margin: const EdgeInsets.symmetric(horizontal: spacingMD, vertical: spacingSM),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: darkPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          side: const BorderSide(color: darkPrimary, width: 1.5),
          textStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: secondaryDark,   // WCAG AA with white (5.74:1)
        foregroundColor: Colors.white,
        elevation: 4,
        highlightElevation: 6,
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkElevatedCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: darkBorderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: darkBorderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: darkPrimary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: darkErrorColor),
        ),
        labelStyle: GoogleFonts.inter(color: darkTextSecondary),
        hintStyle: GoogleFonts.inter(color: darkTextHint),
        floatingLabelStyle: GoogleFonts.inter(color: darkPrimary),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: darkCard,
        selectedItemColor: darkPrimary,
        unselectedItemColor: darkTextHint,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w400),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: darkCard,
        indicatorColor: darkPrimary.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: darkPrimary,
            );
          }
          return GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: darkTextHint,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: darkPrimary, size: 24);
          }
          return const IconThemeData(color: darkTextHint, size: 24);
        }),
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkPrimaryContainer,
        labelStyle: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: darkPrimaryLight,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),
      dividerTheme: const DividerThemeData(
        color: darkBorderSubtle,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXLarge),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: darkCard,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        dragHandleColor: darkTextHint,
        dragHandleSize: const Size(40, 4),
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          side: const BorderSide(color: darkBorderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: darkElevatedCard,
        contentTextStyle: GoogleFonts.inter(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
        ),
      ),
    );
  }
}
