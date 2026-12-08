import 'package:flutter/material.dart';

/// ProCap's indigo night palette. The old names stay so every screen picks the new look up: "gold" is now the warm
/// star and coin colour only, and the main buttons use [primaryGradient].
class AppColors {
  static const navy = Color(0xFF0A1A40);
  static const navyMid = Color(0xFF1A2E6A);
  static const navyLight = Color(0xFF2848A8);
  static const ice = Color(0xFFB0C8F8);
  static const iceDeep = Color(0xFF7AA0EC);
  static const ink = Color(0xFFE0ECFF);
  static const muted = Color(0xFF8FA8DA);
  static const gold = Color(0xFFF6C860);
  static const goldDeep = Color(0xFFE0A93A);
  static const teal = Color(0xFF9CC3FF);
  static const coral = Color(0xFFFF8F87);
  static const mint = Color(0xFF8FDDB8);
  static const cream = Color(0xFFF4F7FF);
  static const card = Color(0xFF15275C);

  /// Glass cards on the night background.
  static Color glass = Colors.white.withValues(alpha: 0.06);
  static Color glassBorder = Colors.white.withValues(alpha: 0.10);

  static const bgGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1C3274), Color(0xFF0F2052), Color(0xFF0A1A40)],
    stops: [0, 0.45, 1],
  );

  /// The main action: ProCap's glossy light indigo, as on the app's Create button.
  static const primaryGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE8F0FF), Color(0xFFB0C8F8), Color(0xFF8DAEF0)],
    stops: [0, 0.55, 1],
  );
  static const goldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFE3A0), Color(0xFFE6AE45)],
  );

  /// Second-choice buttons: a glass pill, as on ProCap's secondary buttons.
  static const tealGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x1AFFFFFF), Color(0x0FFFFFFF)],
  );

  /// Leaving or giving up: a muted red, never shouting.
  static const coralGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF6B3550), Color(0xFF52283F)],
  );
}

/// Small figures and captions, in ProCap's monospace.
const monoFont = 'IBMPlexMono';

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.navy,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.ice,
      brightness: Brightness.dark,
      surface: AppColors.card,
    ),
    fontFamily: 'Inter',
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(fontFamily: 'Inter', color: AppColors.navy, fontSize: 14.5, fontWeight: FontWeight.w600),
      actionTextColor: AppColors.navyLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
