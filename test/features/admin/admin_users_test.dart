import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:urban_tanker_app/core/theme/app_shad_theme.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_management.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_users_screen.dart';

void main() {
  testWidgets('admin users renders at 360x640 without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final users = <AdminRecord>[
      {
        'id': 'admin-1',
        'kind': 'admin',
        'name': 'Operations user',
        'email': 'operations@example.com',
        'phone_e164': '+919876543210',
        'admin_role': 'operations',
        'status': 'approved',
        'is_active': true,
      },
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminUsersProvider.overrideWith((ref) async => users)],
        child: ShadTheme(
          data: AppShadTheme.admin,
          child: const MaterialApp(home: Scaffold(body: AdminUsersScreen())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Operations user'), findsOneWidget);
    expect(find.text('Operations'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
