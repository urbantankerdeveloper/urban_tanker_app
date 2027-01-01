import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'urban_tanker_tokens.dart';

abstract final class AppTheme {
  static final dark = ThemeData(
    useMaterial3: true,
    fontFamily: 'Manrope',
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.teal200,
          onPrimary: AppColors.ink,
          secondary: AppColors.teal400,
          onSecondary: AppColors.ink,
          surface: const Color(0xFF101A1C),
          onSurface: const Color(0xFFE7F1F2),
          error: const Color(0xFFFF8A75),
          onError: const Color(0xFF3A0D07),
        ),
    scaffoldBackgroundColor: const Color(0xFF101A1C),
    dividerColor: const Color(0xFF2A3B3E),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF182528),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF35494C)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF35494C)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.teal200),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFFF8A75)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFFF8A75)),
      ),
    ),
    extensions: const <ThemeExtension<dynamic>>[UrbanTankerTokens.dark],
  );

  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Manrope',
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: AppColors.white,
          secondary: AppColors.teal400,
          onSecondary: AppColors.white,
          surface: AppColors.white,
          onSurface: AppColors.ink,
          error: AppColors.coralStrong,
          onError: AppColors.white,
        ),
    scaffoldBackgroundColor: AppColors.white,
    dividerColor: AppColors.line,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.lineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.lineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.coral),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.coralStrong),
      ),
    ),
    extensions: const <ThemeExtension<dynamic>>[UrbanTankerTokens.light],
  );
}
