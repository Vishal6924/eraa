import 'package:flutter/material.dart';

/// Romantic pastel color palette for Togetherly (Light & Dark modes).
abstract final class AppColors {
  // Brand core colors
  static const Color primary = Color(0xFFD97B8B);
  static const Color primaryLight = Color(0xFFEBA5B1);
  static const Color primaryDark = Color(0xFFB85B6B);

  static const Color secondary = Color(0xFFA8BFA3);
  static const Color secondaryLight = Color(0xFFC8DAC3);
  static const Color secondaryDark = Color(0xFF7D9977);

  static const Color accent = Color(0xFFE8B8A5);
  static const Color accentLight = Color(0xFFF6D9CE);

  // Light mode surfaces & text
  static const Color backgroundLight = Color(0xFFFFF9F6);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFFBF1EE);
  static const Color textPrimaryLight = Color(0xFF39343A);
  static const Color textSecondaryLight = Color(0xFF756C73);
  static const Color borderLight = Color(0xFFEDE0DD);

  // Dark mode surfaces & text
  static const Color backgroundDark = Color(0xFF19171B);
  static const Color surfaceDark = Color(0xFF232026);
  static const Color surfaceVariantDark = Color(0xFF2D2930);
  static const Color textPrimaryDark = Color(0xFFF6EFF2);
  static const Color textSecondaryDark = Color(0xFFB9AEB4);
  static const Color borderDark = Color(0xFF38323B);

  // Semantic colors
  static const Color success = Color(0xFF6CA478);
  static const Color warning = Color(0xFFE0A458);
  static const Color error = Color(0xFFD45D6A);
  static const Color info = Color(0xFF7B9CD9);

  // Soft romantic gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFD97B8B), Color(0xFFE8B8A5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient careGradient = LinearGradient(
    colors: [Color(0xFFD97B8B), Color(0xFFA8BFA3)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient softSurfaceGradientLight = LinearGradient(
    colors: [Color(0xFFFFF9F6), Color(0xFFFBEFEB)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient softSurfaceGradientDark = LinearGradient(
    colors: [Color(0xFF19171B), Color(0xFF241F26)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
