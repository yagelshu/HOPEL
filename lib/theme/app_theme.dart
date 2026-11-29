import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ---------------------------------------------------------------------------
  // Spacing System (8pt Grid)
  // ---------------------------------------------------------------------------
  static const double spacing4 = 4.0;
  static const double spacing8 = 8.0;
  static const double spacing12 = 12.0;
  static const double spacing16 = 16.0;
  static const double spacing20 = 20.0;
  static const double spacing24 = 24.0;
  static const double spacing32 = 32.0;
  static const double spacing40 = 40.0;
  static const double spacing48 = 48.0;
  static const double spacing64 = 64.0;

  // ---------------------------------------------------------------------------
  // Color Tokens
  // ---------------------------------------------------------------------------
  // Backgrounds
  static Color backgroundPrimary = const Color(0xFF0D1210); // Deep Operational Green
  static Color backgroundSecondary = const Color(0xFF141C18); // Elevated Surface
  static Color backgroundTertiary = const Color(0xFF1A241F); // Highest Elevation / Inputs

  // Brand Accents
  static Color primaryGreen = const Color(0xFF244033);
  static Color primaryGreenHover = const Color(0xFF2A4C3C);
  static Color onPrimaryGreen = const Color(0xFFF2F2F2);
  static Color militaryOlive = const Color(0xFF868A78);

  // Semantic Status
  static Color successGreen = const Color(0xFF34C759); // Apple-like crisp green
  static Color warningAmber = const Color(0xFFFF9F0A); // Apple-like crisp amber
  static Color onWarningAmber = const Color(0xFF111827); // Crisp dark text on amber fills
  static Color criticalRed = const Color(0xFFFF453A); // Apple-like crisp red
  static Color infoBlue = const Color(0xFF0A84FF);

  // Borders
  static Color borderSubtle = const Color(0x1AFFFFFF); // 10% white
  static Color borderStrong = const Color(0x33FFFFFF); // 20% white

  // Text
  static Color textPrimary = const Color(0xFFF2F2F2);
  static Color textSecondary = const Color(0xFFA1A1AA); // Zinc 400
  static Color textMuted = const Color(0xFF71717A); // Zinc 500

  static bool isLight = false;

  static void setLightMode() {
    isLight = true;
    backgroundPrimary = const Color(0xFFF4F6F5);
    backgroundSecondary = const Color(0xFFFFFFFF);
    backgroundTertiary = const Color(0xFFE9ECEA);
    primaryGreen = const Color(0xFF166E43);
    primaryGreenHover = const Color(0xFF125A37);
    onPrimaryGreen = const Color(0xFFFFFFFF);
    militaryOlive = const Color(0xFF525B54);
    successGreen = const Color(0xFF1E9E40);
    warningAmber = const Color(0xFFD97706);
    onWarningAmber = const Color(0xFFFFFFFF);
    criticalRed = const Color(0xFFDC2626);
    infoBlue = const Color(0xFF0284C7);
    borderSubtle = const Color(0x18000000);
    borderStrong = const Color(0x2E000000);
    textPrimary = const Color(0xFF111827);
    textSecondary = const Color(0xFF4B5563);
    textMuted = const Color(0xFF6B7280);
  }

  static void setDarkMode() {
    isLight = false;
    backgroundPrimary = const Color(0xFF0D1210);
    backgroundSecondary = const Color(0xFF141C18);
    backgroundTertiary = const Color(0xFF1A241F);
    primaryGreen = const Color(0xFF244033);
    primaryGreenHover = const Color(0xFF2A4C3C);
    onPrimaryGreen = const Color(0xFFF2F2F2);
    militaryOlive = const Color(0xFF868A78);
    successGreen = const Color(0xFF34C759);
    warningAmber = const Color(0xFFFF9F0A);
    onWarningAmber = const Color(0xFF111827);
    criticalRed = const Color(0xFFFF453A);
    infoBlue = const Color(0xFF0A84FF);
    borderSubtle = const Color(0x1AFFFFFF);
    borderStrong = const Color(0x33FFFFFF);
    textPrimary = const Color(0xFFF2F2F2);
    textSecondary = const Color(0xFFA1A1AA);
    textMuted = const Color(0xFF71717A);
  }

  // Backward compatibility aliases (to be replaced progressively)
  static Color get background => backgroundPrimary;
  static Color get cardBackground => backgroundSecondary;
  static Color get inputBackground => backgroundTertiary;
  static Color get textLight => textPrimary;

  // ---------------------------------------------------------------------------
  // Radii
  // ---------------------------------------------------------------------------
  static const BorderRadius radiusSm = BorderRadius.all(Radius.circular(6));
  static const BorderRadius radiusMd = BorderRadius.all(Radius.circular(12));
  static const BorderRadius radiusLg = BorderRadius.all(Radius.circular(16));
  static const BorderRadius radiusXl = BorderRadius.all(Radius.circular(24));
  static const BorderRadius radiusPill = BorderRadius.all(Radius.circular(9999));

  // ---------------------------------------------------------------------------
  // Theme Data (Strictly isolated palettes so darkTheme and lightTheme never cross-pollinate)
  // ---------------------------------------------------------------------------
  static ThemeData get darkTheme {
    const dBgPrimary = Color(0xFF0D1210);
    const dBgSecondary = Color(0xFF141C18);
    const dPrimaryGreen = Color(0xFF244033);
    const dMilitaryOlive = Color(0xFF868A78);
    const dCriticalRed = Color(0xFFFF453A);
    const dBorderSubtle = Color(0x1AFFFFFF);
    const dTextPrimary = Color(0xFFF2F2F2);
    const dTextSecondary = Color(0xFFA1A1AA);
    const dTextMuted = Color(0xFF71717A);

    final baseTextTheme = GoogleFonts.heeboTextTheme(ThemeData.dark().textTheme);

    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: dBgPrimary,
      primaryColor: dPrimaryGreen,
      canvasColor: dBgSecondary,
      cardColor: dBgSecondary,
      dialogTheme: const DialogThemeData(backgroundColor: dBgSecondary),
      textTheme: baseTextTheme.copyWith(
        displayLarge: baseTextTheme.displayLarge?.copyWith(color: dTextPrimary, fontWeight: FontWeight.bold, letterSpacing: -1.0),
        displayMedium: baseTextTheme.displayMedium?.copyWith(color: dTextPrimary, fontWeight: FontWeight.bold, letterSpacing: -0.5),
        headlineLarge: baseTextTheme.headlineLarge?.copyWith(color: dTextPrimary, fontWeight: FontWeight.w600, letterSpacing: -0.5),
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(color: dTextPrimary, fontWeight: FontWeight.w600),
        titleLarge: baseTextTheme.titleLarge?.copyWith(color: dTextPrimary, fontWeight: FontWeight.w600),
        titleMedium: baseTextTheme.titleMedium?.copyWith(color: dTextPrimary, fontWeight: FontWeight.w500),
        bodyLarge: baseTextTheme.bodyLarge?.copyWith(color: dTextPrimary, fontSize: 16),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(color: dTextSecondary, fontSize: 14),
        labelLarge: baseTextTheme.labelLarge?.copyWith(color: dTextPrimary, fontWeight: FontWeight.bold, letterSpacing: 0.5),
        labelMedium: baseTextTheme.labelMedium?.copyWith(color: dTextSecondary, fontWeight: FontWeight.w500),
      ),
      colorScheme: const ColorScheme.dark(
        primary: dPrimaryGreen,
        secondary: dMilitaryOlive,
        surface: dBgSecondary,
        onSurface: dTextPrimary,
        error: dCriticalRed,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: dBgPrimary,
        foregroundColor: dTextPrimary,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
      ),
      dividerColor: dBorderSubtle,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dBgSecondary,
        contentPadding: const EdgeInsets.symmetric(horizontal: spacing16, vertical: spacing16),
        border: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide.none,
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: dPrimaryGreen, width: 2),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: dCriticalRed, width: 2),
        ),
        hintStyle: baseTextTheme.bodyMedium?.copyWith(color: dTextMuted),
        labelStyle: baseTextTheme.bodyMedium?.copyWith(color: dTextSecondary),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: ZoomPageTransitionsBuilder(),
        },
      ),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
    );
  }

  static ThemeData get lightTheme {
    const lBgPrimary = Color(0xFFF4F6F5);
    const lBgSecondary = Color(0xFFFFFFFF);
    const lPrimaryGreen = Color(0xFF166E43);
    const lMilitaryOlive = Color(0xFF525B54);
    const lCriticalRed = Color(0xFFDC2626);
    const lBorderSubtle = Color(0x18000000);
    const lTextPrimary = Color(0xFF111827);
    const lTextSecondary = Color(0xFF4B5563);
    const lTextMuted = Color(0xFF6B7280);

    final baseTextTheme = GoogleFonts.heeboTextTheme(ThemeData.light().textTheme);

    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: lBgPrimary,
      primaryColor: lPrimaryGreen,
      canvasColor: lBgSecondary,
      cardColor: lBgSecondary,
      dialogTheme: const DialogThemeData(backgroundColor: lBgSecondary),
      textTheme: baseTextTheme.copyWith(
        displayLarge: baseTextTheme.displayLarge?.copyWith(color: lTextPrimary, fontWeight: FontWeight.bold, letterSpacing: -1.0),
        displayMedium: baseTextTheme.displayMedium?.copyWith(color: lTextPrimary, fontWeight: FontWeight.bold, letterSpacing: -0.5),
        headlineLarge: baseTextTheme.headlineLarge?.copyWith(color: lTextPrimary, fontWeight: FontWeight.w600, letterSpacing: -0.5),
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(color: lTextPrimary, fontWeight: FontWeight.w600),
        titleLarge: baseTextTheme.titleLarge?.copyWith(color: lTextPrimary, fontWeight: FontWeight.w600),
        titleMedium: baseTextTheme.titleMedium?.copyWith(color: lTextPrimary, fontWeight: FontWeight.w500),
        bodyLarge: baseTextTheme.bodyLarge?.copyWith(color: lTextPrimary, fontSize: 16),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(color: lTextSecondary, fontSize: 14),
        labelLarge: baseTextTheme.labelLarge?.copyWith(color: lTextPrimary, fontWeight: FontWeight.bold, letterSpacing: 0.5),
        labelMedium: baseTextTheme.labelMedium?.copyWith(color: lTextSecondary, fontWeight: FontWeight.w500),
      ),
      colorScheme: const ColorScheme.light(
        primary: lPrimaryGreen,
        secondary: lMilitaryOlive,
        surface: lBgSecondary,
        onSurface: lTextPrimary,
        error: lCriticalRed,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: lBgPrimary,
        foregroundColor: lTextPrimary,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
      ),
      dividerColor: lBorderSubtle,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lBgSecondary,
        contentPadding: const EdgeInsets.symmetric(horizontal: spacing16, vertical: spacing16),
        border: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide.none,
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: lPrimaryGreen, width: 2),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: radiusMd,
          borderSide: BorderSide(color: lCriticalRed, width: 2),
        ),
        hintStyle: baseTextTheme.bodyMedium?.copyWith(color: lTextMuted),
        labelStyle: baseTextTheme.bodyMedium?.copyWith(color: lTextSecondary),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: ZoomPageTransitionsBuilder(),
        },
      ),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
    );
  }
}
