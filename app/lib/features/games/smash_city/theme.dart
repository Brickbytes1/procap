import 'package:flutter/material.dart';

/// ProCap indigo palette: navy glass cards, ice pill buttons, white Inter
/// headings, muted secondary text and small mono captions.
class AppColors {
  static const navy = Color(0xFF0A1A40);
  static const navyMid = Color(0xFF1A2E6A);
  static const card = Color(0xFF15275C);
  static const ice = Color(0xFFB0C8F8);
  static const iceDeep = Color(0xFF7AA0EC);
  static const gold = Color(0xFFF6C860);
  static const coral = Color(0xFFFF8F87); // bombs and danger only
  static const mint = Color(0xFF8FDDB8);
  static const sky = Color(0xFF9CC3FF);
  static const ink = Color(0xFFE0ECFF); // headings and body text
  static const inkSoft = Color(0xFF8FA8DA); // secondary text

  static Color glass = Colors.white.withValues(alpha: 0.06);
  static Color glassBorder = Colors.white.withValues(alpha: 0.10);

  static const bgGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF13285E), navy, Color(0xFF071230)],
    stops: [0.0, 0.55, 1.0],
  );

  static const iceGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFC8DAFC), ice],
  );
}

class AppText {
  static const font = 'Inter';
  static const mono = 'IBMPlexMono';

  /// Inter is a variable font; pick weight through the wght axis.
  static TextStyle style(double size, {Color color = AppColors.ink, double weight = 600, double spacing = 0, List<Shadow>? shadows, double? height}) {
    return TextStyle(
      fontFamily: font,
      fontSize: size,
      color: color,
      letterSpacing: spacing,
      height: height,
      fontVariations: [FontVariation('wght', weight)],
      fontWeight: weight >= 700 ? FontWeight.w700 : (weight >= 600 ? FontWeight.w600 : FontWeight.w500),
      shadows: shadows,
    );
  }

  /// Small uppercase mono caption, like the ProCap section labels.
  static TextStyle caption(double size, {Color color = AppColors.inkSoft, double spacing = 1.4}) {
    return TextStyle(fontFamily: mono, fontSize: size, color: color, letterSpacing: spacing, fontWeight: FontWeight.w500);
  }
}
