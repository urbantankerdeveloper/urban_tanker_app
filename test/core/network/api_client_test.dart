import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/core/config/app_config.dart';
import 'package:urban_tanker_app/core/network/api_client.dart';

void main() {
  test(
    'mock authentication blocks all API requests before network access',
    () async {
      var refreshCalled = false;
      final client = ApiClient(
        config: const AppConfig(
          appEnvironment: 'development',
          apiBaseUrl: 'https://api.example.test/api',
          socketBaseUrl: '',
          googleMapsApiKey: '',
          osmTileUrl: '',
          oneSignalAppId: '',
          mockAuthEnabled: true,
        ),
        readAccessToken: () async => null,
        refreshAccessToken: () async {
          refreshCalled = true;
          return null;
        },
      );

      await expectLater(
        client.dio.get<Object?>('/vendor/dashboard'),
        throwsA(isA<DioException>()),
      );
      expect(refreshCalled, isFalse);
    },
  );
}
