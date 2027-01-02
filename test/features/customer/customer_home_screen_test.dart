import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/core/config/app_config.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/customer/booking/presentation/customer_repository_provider.dart';
import 'package:urban_tanker_app/features/customer/home/presentation/customer_home_screen.dart';

void main() {
  testWidgets('location search is inline and does not open a bottom sheet', (
    tester,
  ) async {
    const geolocatorChannel = MethodChannel(
      'flutter.baseflow.com/geolocator_android',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(geolocatorChannel, (call) async {
          if (call.method == 'isLocationServiceEnabled') return false;
          throw PlatformException(
            code: 'unexpected_method',
            message: call.method,
          );
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(geolocatorChannel, null),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              appEnvironment: 'test',
              apiBaseUrl: '',
              socketBaseUrl: '',
              googleMapsApiKey: '',
              oneSignalAppId: '',
              mockAuthEnabled: false,
            ),
          ),
          authControllerProvider.overrideWith(_SignedOutAuthController.new),
          customerServicesProvider.overrideWith((ref) async => const []),
          customerOrdersProvider.overrideWith((ref) async => const []),
        ],
        child: const MaterialApp(home: CustomerHomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final locationSearch = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Search area, address, or city',
    );
    expect(locationSearch, findsOneWidget);
    await tester.tap(locationSearch);
    await tester.pump();
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _SignedOutAuthController extends AuthController {
  @override
  Future<AuthSession?> build() async => null;
}
