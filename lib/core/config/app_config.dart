import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

class AppConfig {
  const AppConfig({
    required this.appEnvironment,
    required this.apiBaseUrl,
    required this.socketBaseUrl,
    required this.googleMapsApiKey,
    this.mapProvider = 'google',
    this.osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    required this.oneSignalAppId,
    required this.mockAuthEnabled,
  });

  AppConfig.fromEnvironment()
    : appEnvironment = _configuredValue(
        'APP_ENV',
        fallback: kReleaseMode ? 'production' : 'development',
      ),
      apiBaseUrl = _configuredValue(
        'API_BASE_URL',
        fallback: kReleaseMode
            ? 'https://api.urbantanker.in/api'
            : 'http://localhost:8080/api',
      ),
      socketBaseUrl = _configuredValue('SOCKET_BASE_URL'),
      googleMapsApiKey = _configuredValue('GOOGLE_MAPS_API_KEY'),
      mapProvider = _configuredValue('MAP_PROVIDER', fallback: 'google'),
      osmTileUrl = _configuredValue(
        'OSM_TILE_URL',
        fallback: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      ),
      oneSignalAppId = _configuredValue('ONESIGNAL_APP_ID'),
      mockAuthEnabled =
          !kReleaseMode &&
          (const bool.fromEnvironment('MOCK_AUTH') ||
              _configuredValue('MOCK_AUTH').toLowerCase() == 'true');

  final String appEnvironment;
  final String apiBaseUrl;
  final String socketBaseUrl;
  final String googleMapsApiKey;
  final String mapProvider;
  final String osmTileUrl;
  final String oneSignalAppId;
  final bool mockAuthEnabled;
}

String _configuredValue(String name, {String fallback = ''}) {
  if (!dotenv.isInitialized) return fallback;
  final value = dotenv.env[name]?.trim();
  return value == null || value.isEmpty ? fallback : value;
}
