import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/core/theme/app_appearance_setting.dart';
import 'package:urban_tanker_app/core/theme/app_theme_mode_provider.dart';

void main() {
  testWidgets('dark mode setting updates the selected appearance', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appThemeModeProvider.overrideWith(_TestThemeModeController.new),
        ],
        child: const MaterialApp(home: Scaffold(body: AppAppearanceSetting())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dark mode'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
  });
}

class _TestThemeModeController extends AppThemeModeController {
  @override
  Future<ThemeMode> build() async => ThemeMode.light;

  @override
  Future<void> setDarkMode(bool enabled) async {
    state = AsyncData(enabled ? ThemeMode.dark : ThemeMode.light);
  }
}
