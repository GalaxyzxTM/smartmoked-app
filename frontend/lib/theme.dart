import 'package:flutter/material.dart';

// The app's look in one place: colours, gradients and the Material theme
// every screen draws with. Changing a colour here changes it everywhere.

class AppColors {
  static const navy = Color(0xFF121A4F);
  static const blue = Color(0xFF2347C8);
  static const teal = Color(0xFF0EA5A0);
  static const buttonTeal = Color(0xFF0E9F9A);

  static const background = Color(0xFFF3F5FA);
  static const ink = Color(0xFF0F172A); // main text
  static const inkSoft = Color(0xFF5B6478); // labels, secondary text
  static const inkFaint = Color(0xFF8A93A8); // hints, small print
  static const body = Color(0xFF334058); // report text in lists

  static const fieldFill = Color(0xFFF5F7FC);
  static const fieldBorder = Color(0xFFE3E8F2);
  static const iconTile = Color(0xFFEEF2FB);

  static const danger = Color(0xFFB42318);
  static const dangerBg = Color(0xFFFFF0EE);
  static const dangerBorder = Color(0xFFF7C9C3);
  static const dangerStrong = Color(0xFFE5372B);
  static const dangerText = Color(0xFF8C1D18);

  static const warningBg = Color(0xFFFFF4E5);
  static const warningBorder = Color(0xFFF6D8A8);
  static const warningText = Color(0xFF7A4A00);

  static const success = Color(0xFF0A6F5E);
  static const successBg = Color(0xFFE8F7F4);
}

class AppGradients {
  // Resident screens' headers: navy -> civic blue -> teal.
  static const header = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.navy, AppColors.blue, AppColors.teal],
    stops: [0, 0.58, 1],
  );

  // Staff headers: darker and violet, so the two areas never look alike.
  static const staffHeader = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A0F2E), Color(0xFF1B2A7A), Color(0xFF3B2FA0)],
    stops: [0, 0.6, 1],
  );

  // The main buttons.
  static const button = LinearGradient(colors: [AppColors.blue, AppColors.buttonTeal]);
}

// Soft navy shadow under cards and main buttons.
List<BoxShadow> softShadow({double opacity = 0.16}) => [
      BoxShadow(
        color: AppColors.navy.withValues(alpha: opacity),
        blurRadius: 24,
        offset: const Offset(0, 8),
        spreadRadius: -10,
      ),
    ];

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.blue,
    primary: AppColors.blue,
    secondary: AppColors.teal,
    error: AppColors.danger,
    errorContainer: AppColors.dangerBg,
    onErrorContainer: AppColors.dangerText,
    surface: Colors.white,
  );
  final fieldShape = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: AppColors.fieldBorder, width: 1.5),
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy, // under the gradient
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shadowColor: AppColors.navy.withValues(alpha: 0.35),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: fieldShape,
      enabledBorder: fieldShape,
      focusedBorder: fieldShape.copyWith(borderSide: const BorderSide(color: AppColors.blue, width: 2)),
      labelStyle: const TextStyle(color: AppColors.inkSoft),
      floatingLabelStyle: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w600),
      helperStyle: const TextStyle(color: AppColors.inkFaint),
      counterStyle: const TextStyle(color: AppColors.inkFaint, fontWeight: FontWeight.w600),
      prefixIconColor: AppColors.inkFaint,
      suffixIconColor: AppColors.inkSoft,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.blue),
  );
}
