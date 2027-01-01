import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => FlutterSecureStorage(),
);

final sessionTokenStoreProvider = Provider<SessionTokenStore>(
  (ref) => SessionTokenStore(ref.watch(secureStorageProvider)),
);

class SessionTokenStore {
  SessionTokenStore(this._storage);

  static const _accessTokenKey = 'session.access_token';
  static const _refreshTokenKey = 'session.refresh_token';

  final FlutterSecureStorage _storage;
  String? _accessToken;
  String? _refreshToken;

  Future<String?> readAccessToken() async {
    return _accessToken ??= await _storage.read(key: _accessTokenKey);
  }

  Future<String?> readRefreshToken() async {
    return _refreshToken ??= await _storage.read(key: _refreshTokenKey);
  }

  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }
}
