import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../domain/entities/auth_session.dart';
import 'auth_controller.dart';

class RolePickerScreen extends ConsumerWidget {
  const RolePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final session = authState.asData?.value;
    final roles = session?.roles ?? const <UserRole>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Choose an account role')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Continue as',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text('Choose which Urban Tanker account you want to use.'),
            const SizedBox(height: 20),
            for (final role in roles) ...[
              OutlinedButton(
                onPressed: authState.isLoading
                    ? null
                    : () async {
                        try {
                          final selected = await ref
                              .read(authControllerProvider.notifier)
                              .selectRole(role);
                          if (context.mounted) {
                            context.go(
                              '/auth/mpin?mode=setup&role=${selected.role.routeSegment}',
                            );
                          }
                        } on Exception {
                          // The server error is shown below.
                        }
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size.fromHeight(56),
                  side: const BorderSide(color: AppColors.lineStrong),
                ),
                child: Text(role.label),
              ),
              const SizedBox(height: 10),
            ],
            if (authState.hasError) ...[
              const SizedBox(height: 8),
              Text(
                authState.error is Exception
                    ? authState.error.toString()
                    : 'Unable to select this role. Try again.',
                style: const TextStyle(color: AppColors.coralStrong),
              ),
            ],
            if (session == null)
              PrimaryButton(
                label: 'Return to login',
                onPressed: () => context.go('/auth/password'),
              ),
          ],
        ),
      ),
    );
  }
}
