import 'package:material_ui/material_ui.dart';

import 'urban_tanker_tokens.dart';

class PartnerThemeTokens extends ThemeExtension<PartnerThemeTokens> {
  const PartnerThemeTokens({
    required this.primary,
    required this.darkSurface,
    required this.darkerSurface,
    required this.pageBackground,
    required this.muted,
    required this.hint,
    required this.border,
    required this.borderStrong,
    required this.success,
    required this.successBright,
    required this.successDark,
    required this.warning,
    required this.warningBright,
    required this.warningTint,
    required this.danger,
    required this.white,
  });

  static const light = PartnerThemeTokens(
    primary: Color(0xFF0E4F58),
    darkSurface: Color(0xFF0B3A41),
    darkerSurface: Color(0xFF072A30),
    pageBackground: Color(0xFFF1F5F9),
    muted: Color(0xFF64748B),
    hint: Color(0xFF9AA4B3),
    border: Color(0xFFE8EEF0),
    borderStrong: Color(0xFFDCE5E8),
    success: Color(0xFF059669),
    successBright: Color(0xFF10B981),
    successDark: Color(0xFF065F46),
    warning: Color(0xFFF59E0B),
    warningBright: Color(0xFFFBBF24),
    warningTint: Color(0xFFFFFBEB),
    danger: Color(0xFFE11D48),
    white: Color(0xFFFFFFFF),
  );

  final Color primary;
  final Color darkSurface;
  final Color darkerSurface;
  final Color pageBackground;
  final Color muted;
  final Color hint;
  final Color border;
  final Color borderStrong;
  final Color success;
  final Color successBright;
  final Color successDark;
  final Color warning;
  final Color warningBright;
  final Color warningTint;
  final Color danger;
  final Color white;

  @override
  PartnerThemeTokens copyWith({
    Color? primary,
    Color? darkSurface,
    Color? darkerSurface,
    Color? pageBackground,
    Color? muted,
    Color? hint,
    Color? border,
    Color? borderStrong,
    Color? success,
    Color? successBright,
    Color? successDark,
    Color? warning,
    Color? warningBright,
    Color? warningTint,
    Color? danger,
    Color? white,
  }) {
    return PartnerThemeTokens(
      primary: primary ?? this.primary,
      darkSurface: darkSurface ?? this.darkSurface,
      darkerSurface: darkerSurface ?? this.darkerSurface,
      pageBackground: pageBackground ?? this.pageBackground,
      muted: muted ?? this.muted,
      hint: hint ?? this.hint,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      success: success ?? this.success,
      successBright: successBright ?? this.successBright,
      successDark: successDark ?? this.successDark,
      warning: warning ?? this.warning,
      warningBright: warningBright ?? this.warningBright,
      warningTint: warningTint ?? this.warningTint,
      danger: danger ?? this.danger,
      white: white ?? this.white,
    );
  }

  @override
  PartnerThemeTokens lerp(covariant PartnerThemeTokens? other, double t) {
    if (other == null) return this;
    return PartnerThemeTokens(
      primary: Color.lerp(primary, other.primary, t)!,
      darkSurface: Color.lerp(darkSurface, other.darkSurface, t)!,
      darkerSurface: Color.lerp(darkerSurface, other.darkerSurface, t)!,
      pageBackground: Color.lerp(pageBackground, other.pageBackground, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      hint: Color.lerp(hint, other.hint, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      success: Color.lerp(success, other.success, t)!,
      successBright: Color.lerp(successBright, other.successBright, t)!,
      successDark: Color.lerp(successDark, other.successDark, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBright: Color.lerp(warningBright, other.warningBright, t)!,
      warningTint: Color.lerp(warningTint, other.warningTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      white: Color.lerp(white, other.white, t)!,
    );
  }
}

abstract final class PartnerTheme {
  static ThemeData apply(ThemeData base) {
    const tokens = PartnerThemeTokens.light;
    return base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: 'Inter'),
      scaffoldBackgroundColor: tokens.pageBackground,
      colorScheme: base.colorScheme.copyWith(
        primary: tokens.primary,
        onPrimary: tokens.white,
        secondary: tokens.successBright,
        surface: tokens.white,
        onSurface: tokens.darkerSurface,
        error: tokens.danger,
        onError: tokens.white,
      ),
      dividerColor: tokens.border,
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        fillColor: tokens.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.primary),
        ),
      ),
      extensions: const <ThemeExtension<dynamic>>[
        UrbanTankerTokens.light,
        PartnerThemeTokens.light,
      ],
    );
  }
}
