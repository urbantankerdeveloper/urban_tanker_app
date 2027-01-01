import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_management.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_partner_detail_screen.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';

void main() {
  testWidgets(
    'partner detail renders documents and expires warning at 360x640',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final detail = <String, Object?>{
        'id': 'application-1',
        'reference': 'PA-001',
        'status': 'under_review',
        'partner_type': 'vendor',
        'business_name': 'Kaveri Tanker Services',
        'phone_masked': '+91 98•••••120',
        'service_zone': 'Hoodi',
        'vehicle_count': 12,
      };
      final documents = <AdminRecord>[
        {
          'id': 'document-1',
          'documentType': 'Insurance',
          'verification': 'pending',
          'expiresOn': DateTime.now()
              .add(const Duration(days: 12))
              .toIso8601String(),
          'downloadUrl': 'https://example.com/document',
        },
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            adminPartnerDetailProvider.overrideWith(
              (ref, query) async => detail,
            ),
            adminPartnerDocumentsProvider.overrideWith(
              (ref, query) async => documents,
            ),
            adminPartnerHistoryProvider.overrideWith(
              (ref, id) async => const [],
            ),
          ],
          child: const MaterialApp(
            home: AdminPartnerDetailScreen(
              type: 'application',
              id: 'application-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Partner details'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Expires in'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Expires in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
