import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'app_colors.dart';

abstract final class AppShadTheme {
  static const adminPrimary = Color(0xFF0E4F58);

  static final light = ShadThemeData(
    brightness: Brightness.light,
    colorScheme: const ShadColorScheme(
      background: AppColors.white,
      foreground: AppColors.ink,
      card: AppColors.white,
      cardForeground: AppColors.ink,
      popover: AppColors.white,
      popoverForeground: AppColors.ink,
      primary: AppColors.primary,
      primaryForeground: AppColors.white,
      secondary: AppColors.teal50,
      secondaryForeground: AppColors.primary,
      muted: AppColors.paper,
      mutedForeground: AppColors.muted,
      accent: AppColors.teal50,
      accentForeground: AppColors.primary,
      destructive: AppColors.coralStrong,
      destructiveForeground: AppColors.white,
      border: AppColors.line,
      input: AppColors.lineStrong,
      ring: AppColors.primary,
      selection: AppColors.teal100,
    ),
    radius: BorderRadius.circular(14),
    textTheme: ShadTextTheme(family: 'Manrope'),
  );

  static final partner = ShadThemeData(
    brightness: Brightness.light,
    colorScheme: const ShadColorScheme(
      background: AppColors.white,
      foreground: AppColors.ink,
      card: AppColors.white,
      cardForeground: AppColors.ink,
      popover: AppColors.white,
      popoverForeground: AppColors.ink,
      primary: Color(0xFF0E4F58),
      primaryForeground: AppColors.white,
      secondary: AppColors.teal50,
      secondaryForeground: AppColors.primary,
      muted: AppColors.paper,
      mutedForeground: AppColors.muted,
      accent: AppColors.teal50,
      accentForeground: AppColors.primary,
      destructive: AppColors.coralStrong,
      destructiveForeground: AppColors.white,
      border: AppColors.line,
      input: AppColors.lineStrong,
      ring: Color(0xFF0E4F58),
      selection: AppColors.teal100,
    ),
    radius: BorderRadius.circular(14),
    textTheme: ShadTextTheme(family: 'Manrope'),
  );

  static final admin = ShadThemeData(
    brightness: Brightness.light,
    colorScheme: const ShadColorScheme(
      background: AppColors.white,
      foreground: AppColors.ink,
      card: AppColors.white,
      cardForeground: AppColors.ink,
      popover: AppColors.white,
      popoverForeground: AppColors.ink,
      primary: adminPrimary,
      primaryForeground: AppColors.white,
      secondary: AppColors.teal50,
      secondaryForeground: adminPrimary,
      muted: AppColors.paper,
      mutedForeground: AppColors.muted,
      accent: AppColors.teal50,
      accentForeground: adminPrimary,
      destructive: AppColors.coralStrong,
      destructiveForeground: AppColors.white,
      border: AppColors.line,
      input: AppColors.lineStrong,
      ring: adminPrimary,
      selection: AppColors.teal100,
    ),
    radius: BorderRadius.circular(14),
    textTheme: ShadTextTheme(family: 'Manrope'),
  );

  static final dark = _dark(Color(0xFF62C8D6), const Color(0xFF062F34));

  static final partnerDark = _dark(Color(0xFF62C8D6), const Color(0xFF062F34));

  static final adminDark = _dark(Color(0xFF77C9D0), const Color(0xFF062F34));

  static ShadThemeData _dark(Color primary, Color primaryForeground) =>
      ShadThemeData(
        brightness: Brightness.dark,
        colorScheme: ShadColorScheme(
          background: Color(0xFF101A1C),
          foreground: Color(0xFFE7F1F2),
          card: Color(0xFF172326),
          cardForeground: Color(0xFFE7F1F2),
          popover: Color(0xFF1B2A2D),
          popoverForeground: Color(0xFFE7F1F2),
          primary: primary,
          primaryForeground: primaryForeground,
          secondary: Color(0xFF203337),
          secondaryForeground: Color(0xFFD7E6E8),
          muted: Color(0xFF1B2A2D),
          mutedForeground: Color(0xFF9AABAD),
          accent: Color(0xFF203337),
          accentForeground: Color(0xFFD7E6E8),
          destructive: Color(0xFFE87966),
          destructiveForeground: Color(0xFF2A0C08),
          border: Color(0xFF2A3B3E),
          input: Color(0xFF35494C),
          ring: primary,
          selection: Color(0xFF24474D),
        ),
        radius: BorderRadius.circular(14),
        textTheme: ShadTextTheme(family: 'Manrope'),
      );
}
