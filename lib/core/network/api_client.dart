import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../errors/api_failure.dart';
import '../storage/session_token_store.dart';

typedef AccessTokenRefresher = Future<String?> Function();

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokens = ref.watch(sessionTokenStoreProvider);
  final refreshDio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      contentType: Headers.jsonContentType,
      headers: const {'x-client-platform': 'mobile'},
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  return ApiClient(
    config: config,
    readAccessToken: tokens.readAccessToken,
    refreshAccessToken: () async {
      final refreshToken = await tokens.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        return null;
      }
      final response = await refreshDio.post<Object?>(
        '/auth/mobile-refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = response.data;
      if (data is! Map ||
          data['accessToken'] is! String ||
          data['refreshToken'] is! String) {
        throw const FormatException('Invalid token refresh response.');
      }
      final accessToken = data['accessToken']! as String;
      final nextRefreshToken = data['refreshToken']! as String;
      await tokens.writeTokens(
        accessToken: accessToken,
        refreshToken: nextRefreshToken,
      );
      return accessToken;
    },
  );
});

class ApiClient {
  ApiClient({
    required AppConfig config,
    required Future<String?> Function() readAccessToken,
    AccessTokenRefresher? refreshAccessToken,
  }) : dio = Dio(
         BaseOptions(
           baseUrl: config.apiBaseUrl,
           connectTimeout: const Duration(seconds: 15),
           receiveTimeout: const Duration(seconds: 20),
           sendTimeout: const Duration(seconds: 20),
           contentType: Headers.jsonContentType,
           headers: const {'x-client-platform': 'mobile'},
         ),
       ) {
    dio.interceptors.add(
      _SessionInterceptor(
        dio: dio,
        readAccessToken: readAccessToken,
        refreshAccessToken: refreshAccessToken,
      ),
    );
    dio.interceptors.add(ApiErrorInterceptor());
    if (config.mockAuthEnabled) {
      dio.interceptors.add(_MockAuthRequestBlocker());
    }
  }

  final Dio dio;
}

class _MockAuthRequestBlocker extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    handler.reject(
      DioException(
        requestOptions: options,
        type: DioExceptionType.cancel,
        error:
            'API requests are disabled while mock authentication is enabled.',
      ),
    );
  }
}

class _SessionInterceptor extends Interceptor {
  _SessionInterceptor({
    required this.dio,
    required this.readAccessToken,
    required this.refreshAccessToken,
  });

  final Dio dio;
  final Future<String?> Function() readAccessToken;
  final AccessTokenRefresher? refreshAccessToken;
  Future<String?>? _pendingRefresh;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra['authRetried'] != true) {
      final token = await readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        options.extra['authRetried'] == true ||
        _isPublicAuthRequest(options.path) ||
        refreshAccessToken == null) {
      handler.next(err);
      return;
    }

    late final String? token;
    try {
      token = await _refreshToken();
    } on DioException catch (refreshErr) {
      handler.next(refreshErr);
      return;
    }

    if (token == null || token.isEmpty) {
      handler.next(err);
      return;
    }

    options
      ..headers['Authorization'] = 'Bearer $token'
      ..extra['authRetried'] = true;

    try {
      final response = await dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryErr) {
      handler.next(retryErr);
    }
  }

  bool _isPublicAuthRequest(String path) {
    return path.endsWith('/auth/login') ||
        path.endsWith('/auth/signup') ||
        path.endsWith('/auth/phone/request-otp') ||
        path.endsWith('/auth/phone/verify-otp') ||
        path.endsWith('/auth/mobile-refresh');
  }

  Future<String?> _refreshToken() {
    final pendingRefresh = _pendingRefresh;
    if (pendingRefresh != null) {
      return pendingRefresh;
    }

    final refresh = refreshAccessToken;
    if (refresh == null) {
      return Future<String?>.value();
    }

    final operation = refresh();
    _pendingRefresh = operation;
    return operation.whenComplete(() {
      _pendingRefresh = null;
    });
  }
}

class ApiErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    handler.next(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: ApiFailure.fromDioException(err),
      ),
    );
  }
}
