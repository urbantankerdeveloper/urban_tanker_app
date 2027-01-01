import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

class UrbanTankerTokens extends ThemeExtension<UrbanTankerTokens> {
  const UrbanTankerTokens({
    required this.success,
    required this.warning,
    required this.danger,
    required this.information,
    required this.muted,
    required this.line,
  });

  static const light = UrbanTankerTokens(
    success: AppColors.mint,
    warning: AppColors.yellow,
    danger: AppColors.coral,
    information: AppColors.aqua,
    muted: AppColors.muted,
    line: AppColors.line,
  );

  static const dark = UrbanTankerTokens(
    success: Color(0xFF286A51),
    warning: Color(0xFF795B1F),
    danger: Color(0xFF8B3528),
    information: AppColors.teal200,
    muted: Color(0xFF9AABAD),
    line: Color(0xFF2A3B3E),
  );

  final Color success;
  final Color warning;
  final Color danger;
  final Color information;
  final Color muted;
  final Color line;

  @override
  UrbanTankerTokens copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? information,
    Color? muted,
    Color? line,
  }) {
    return UrbanTankerTokens(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      information: information ?? this.information,
      muted: muted ?? this.muted,
      line: line ?? this.line,
    );
  }

  @override
  UrbanTankerTokens lerp(covariant UrbanTankerTokens? other, double t) {
    if (other == null) {
      return this;
    }

    return UrbanTankerTokens(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      information: Color.lerp(information, other.information, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
    );
  }
}
