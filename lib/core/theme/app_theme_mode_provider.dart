import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../storage/session_token_store.dart';

final appThemeModeProvider =
    AsyncNotifierProvider<AppThemeModeController, ThemeMode>(
      AppThemeModeController.new,
    );

class AppThemeModeController extends AsyncNotifier<ThemeMode> {
  static const _preferenceKey = 'app.theme_mode';

  @override
  Future<ThemeMode> build() async {
    final storedMode = await ref
        .watch(secureStorageProvider)
        .read(key: _preferenceKey);
    return storedMode == 'dark' ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> setDarkMode(bool enabled) async {
    final previousMode = state.asData?.value ?? ThemeMode.light;
    final nextMode = enabled ? ThemeMode.dark : ThemeMode.light;
    state = AsyncData(nextMode);
    try {
      await ref
          .read(secureStorageProvider)
          .write(key: _preferenceKey, value: enabled ? 'dark' : 'light');
    } on PlatformException {
      state = AsyncData(previousMode);
      rethrow;
    } on MissingPluginException {
      state = AsyncData(previousMode);
      rethrow;
    }
  }
}
