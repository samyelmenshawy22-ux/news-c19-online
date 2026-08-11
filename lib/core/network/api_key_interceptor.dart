import 'package:dio/dio.dart';
import 'package:news_app_c19/core/network/api_constants.dart';

class ApiKeyInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['X-Api-Key'] = ApiConstants.apiKey;
    handler.next(options);
  }
}
