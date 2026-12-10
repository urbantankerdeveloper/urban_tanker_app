import 'package:dio/dio.dart';

sealed class ApiFailure {
  const ApiFailure(this.message);

  final String message;

  factory ApiFailure.fromDioException(DioException exception) {
    final statusCode = exception.response?.statusCode;
    if (statusCode == 401) {
      return const ApiAuthenticationFailure();
    }
    if (statusCode == 422) {
      return const ApiValidationFailure();
    }
    if (statusCode != null && statusCode >= 500) {
      return const ApiServerFailure();
    }
    if (exception.type == DioExceptionType.connectionError ||
        exception.type == DioExceptionType.connectionTimeout ||
        exception.type == DioExceptionType.receiveTimeout ||
        exception.type == DioExceptionType.sendTimeout) {
      return const ApiConnectionFailure();
    }
    return const ApiUnknownFailure();
  }
}

final class ApiAuthenticationFailure extends ApiFailure {
  const ApiAuthenticationFailure() : super('Your session has expired.');
}

final class ApiValidationFailure extends ApiFailure {
  const ApiValidationFailure()
    : super('Please check the information and try again.');
}

final class ApiServerFailure extends ApiFailure {
  const ApiServerFailure() : super('The service is temporarily unavailable.');
}

final class ApiConnectionFailure extends ApiFailure {
  const ApiConnectionFailure() : super('Check your connection and try again.');
}

final class ApiUnknownFailure extends ApiFailure {
  const ApiUnknownFailure() : super('The request could not be completed.');
}
