import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/core/config/app_config.dart';
import 'package:urban_tanker_app/core/maps/app_map.dart';

void main() {
  testWidgets(
    'shows a configuration error when the Google Maps key is absent',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(
                appEnvironment: 'development',
                apiBaseUrl: 'http://localhost:8080/api',
                socketBaseUrl: '',
                googleMapsApiKey: '',
                oneSignalAppId: '',
                mockAuthEnabled: false,
              ),
            ),
          ],
          child: const MaterialApp(
            home: SizedBox(
              height: 300,
              child: AppMap(
                initialCamera: AppMapCamera(
                  center: AppMapPoint(13.0827, 80.2707),
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        find.text('Configure GOOGLE_MAPS_API_KEY to load maps.'),
        findsOneWidget,
      );
    },
  );
}
