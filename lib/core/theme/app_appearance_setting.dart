import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme_mode_provider.dart';

class AppAppearanceSetting extends ConsumerWidget {
  const AppAppearanceSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modeState = ref.watch(appThemeModeProvider);
    final isDark = modeState.asData?.value == ThemeMode.dark;
    return Card(
      child: SwitchListTile.adaptive(
        secondary: const Icon(Icons.dark_mode_outlined),
        title: const Text('Dark mode'),
        subtitle: Text(
          modeState.hasError
              ? 'Could not load the saved appearance preference.'
              : 'Use a dark appearance throughout the app.',
        ),
        value: isDark,
        onChanged: modeState.isLoading
            ? null
            : (enabled) => unawaited(_setDarkMode(context, ref, enabled)),
      ),
    );
  }

  Future<void> _setDarkMode(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    try {
      await ref.read(appThemeModeProvider.notifier).setDarkMode(enabled);
    } on PlatformException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The appearance setting could not be saved.'),
          ),
        );
      }
    } on MissingPluginException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Secure settings storage is unavailable.'),
          ),
        );
      }
    }
  }
}
