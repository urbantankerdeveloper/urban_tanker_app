import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/core/errors/api_failure.dart';

void main() {
  test('maps an unauthorized response to an authentication failure', () {
    final request = RequestOptions(path: '/session');
    final exception = DioException(
      requestOptions: request,
      response: Response(requestOptions: request, statusCode: 401),
    );

    expect(
      ApiFailure.fromDioException(exception),
      isA<ApiAuthenticationFailure>(),
    );
  });

  test('maps connection failures without exposing transport details', () {
    final exception = DioException(
      requestOptions: RequestOptions(path: '/session'),
      type: DioExceptionType.connectionError,
      message: 'private connection detail',
    );

    expect(ApiFailure.fromDioException(exception), isA<ApiConnectionFailure>());
    expect(
      ApiFailure.fromDioException(exception).message,
      isNot(contains('private connection detail')),
    );
  });
}
