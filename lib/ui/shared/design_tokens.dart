import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Primary - soft lavender/purple
  static const primary = Color(0xFF7C5CFC);
  static const primaryLight = Color(0xFFBBADFF);
  static const primaryBg = Color(0xFFF0EDFF);

  // Surface & Background
  static const surface = Color(0xFFFAFAF9);
  static const surfaceCard = Color(0xFFFFFFFF);
  static const background = Color(0xFFF5F3EF);
  static const backgroundDark = Color(0xFF1A1A2E);

  // Text
  static const textPrimary = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF6B7280);
  static const textOnDark = Color(0xFFFFFFFF);

  // Accents
  static const amber = Color(0xFFF59E0B);
  static const pink = Color(0xFFF472B6);
  static const mint = Color(0xFF6EE7B7);
  static const coral = Color(0xFFFB7185);

  // Semantic
  static const success = Color(0xFF10B981);
  static const error = Color(0xFFEF4444);
  static const warning = Color(0xFFF59E0B);

  // Connection status
  static const connected = Color(0xFF10B981);
  static const connecting = Color(0xFFF59E0B);
  static const disconnected = Color(0xFFEF4444);
}

class AppTypography {
  AppTypography._();

  static const displayLarge = TextStyle(
    fontSize: 28, fontWeight: FontWeight.w800, height: 1.2,
    color: AppColors.textPrimary,
  );
  static const displayMedium = TextStyle(
    fontSize: 24, fontWeight: FontWeight.w700, height: 1.3,
    color: AppColors.textPrimary,
  );
  static const titleLarge = TextStyle(
    fontSize: 20, fontWeight: FontWeight.w700, height: 1.3,
    color: AppColors.textPrimary,
  );
  static const titleMedium = TextStyle(
    fontSize: 18, fontWeight: FontWeight.w600, height: 1.4,
    color: AppColors.textPrimary,
  );
  static const bodyLarge = TextStyle(
    fontSize: 16, fontWeight: FontWeight.w400, height: 1.5,
    color: AppColors.textPrimary,
  );
  static const bodyMedium = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w400, height: 1.5,
    color: AppColors.textPrimary,
  );
  static const caption = TextStyle(
    fontSize: 12, fontWeight: FontWeight.w500, height: 1.4,
    color: AppColors.textSecondary,
  );
  static const label = TextStyle(
    fontSize: 13, fontWeight: FontWeight.w600, height: 1.3,
    letterSpacing: 0.3,
    color: AppColors.textPrimary,
  );
}

class AppDimens {
  AppDimens._();

  static const radiusSmall = 8.0;
  static const radiusMedium = 12.0;
  static const radiusLarge = 16.0;
  static const radiusXL = 20.0;
  static const radiusCard = 24.0;
  static const radiusFull = 999.0;

  static const spacingXS = 4.0;
  static const spacingSM = 8.0;
  static const spacingMD = 12.0;
  static const spacingLG = 16.0;
  static const spacingXL = 24.0;
  static const spacingXXL = 32.0;
  static const spacing3XL = 48.0;

  static const cardShadow = BoxShadow(
    color: Color(0x14000000),
    blurRadius: 12,
    offset: Offset(0, 4),
  );

  static const cardShadowHover = BoxShadow(
    color: Color(0x1F000000),
    blurRadius: 20,
    offset: Offset(0, 8),
  );
}

class AppGradients {
  AppGradients._();

  static const darkBackground = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1A1A2E), Color(0xFF16213E), Color(0xFF0F3460)],
  );

  static const primaryButton = LinearGradient(
    colors: [AppColors.primary, AppColors.primaryLight],
  );
}

class AppAssets {
  AppAssets._();
  static const logo = 'assets/images/logo.png';
  static const double logoSize = 80;
}

/// Adaptive layout detection.
enum DeviceLayout { phone, tablet }

DeviceLayout getDeviceLayout(BuildContext context) {
  final shortestSide = MediaQuery.of(context).size.shortestSide;
  return shortestSide >= 600 ? DeviceLayout.tablet : DeviceLayout.phone;
}
