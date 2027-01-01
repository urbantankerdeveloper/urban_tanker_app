import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/core/config/app_config.dart';

void main() {
  tearDown(dotenv.clean);

  test('reads client settings from loaded dotenv values', () {
    dotenv.loadFromString(
      envString: '''
API_BASE_URL=https://staging.example.test/api
GOOGLE_MAPS_API_KEY=maps-client-key
ONESIGNAL_APP_ID=push-app-id
MOCK_AUTH=true
''',
    );

    final config = AppConfig.fromEnvironment();

    expect(config.apiBaseUrl, 'https://staging.example.test/api');
    expect(config.googleMapsApiKey, 'maps-client-key');
    expect(config.oneSignalAppId, 'push-app-id');
    expect(config.mockAuthEnabled, isTrue);
  });

  test('uses the development API URL when the env value is blank', () {
    dotenv.loadFromString(envString: 'API_BASE_URL=\n');

    expect(AppConfig.fromEnvironment().apiBaseUrl, 'http://localhost:8080/api');
  });

  test('uses configured OSM tiles and does not use public tiles in production', () {
    dotenv.loadFromString(
      envString: '''
APP_ENV=production
OSM_TILE_URL=https://tiles.example.test/{z}/{x}/{y}.png
''',
    );
    expect(
      AppConfig.fromEnvironment().osmTileUrl,
      'https://tiles.example.test/{z}/{x}/{y}.png',
    );

    dotenv.loadFromString(envString: 'APP_ENV=production\nOSM_TILE_URL=\n');
    expect(AppConfig.fromEnvironment().osmTileUrl, isEmpty);
  });
}
