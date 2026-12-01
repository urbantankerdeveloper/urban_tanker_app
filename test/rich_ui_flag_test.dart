import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/app/auth_feature_flags.dart';
import 'package:urban_tanker_app/core/design_system/theme.dart';

void main() {
  test('the legacy source name aliases the one rich UI flag', () {
    expect(AuthFeatureFlags.newUiEnabled, AuthFeatureFlags.richUi);
  });

  test('map restriction follows its build-time flag', () {
    const expected = bool.fromEnvironment(
      'RESTRICT_MAP_TO_CHENNAI',
      defaultValue: true,
    );
    expect(AuthFeatureFlags.restrictMapToChennai, expected);
  });

  test('both shared themes use Material 3 and honor reduced-motion mode', () {
    for (final theme in [buildLightTheme(), buildDarkTheme()]) {
      expect(theme.useMaterial3, isTrue);
      for (final builder in theme.pageTransitionsTheme.builders.values) {
        expect(
          builder.transitionDuration,
          AuthFeatureFlags.richUi ? isNot(Duration.zero) : Duration.zero,
        );
      }
    }
  });
}
