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
}
