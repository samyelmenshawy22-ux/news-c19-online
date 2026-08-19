import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/dio_exception_handler.dart';

void main() {
  final options = RequestOptions(path: '/top-headlines/sources');

  test('uses the message News API sends back', () {
    final error = mapApiException(
      DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: options,
          statusCode: 401,
          data: {'status': 'error', 'message': 'Your API key is invalid.'},
        ),
      ),
    );
    expect(error, isA<ApiException>());
    expect(error.statusCode, 401);
    expect('$error', 'Your API key is invalid.');
  });

  test('falls back to a friendly message when there is no body message', () {
    final error = mapApiException(
      DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      ),
    );
    expect('$error', 'No internet connection. Please check your network.');
  });
}
