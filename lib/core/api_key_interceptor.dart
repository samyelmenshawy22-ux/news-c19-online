import 'package:dio/dio.dart';
import 'package:news_app_c19/core/api_constant.dart';

class ApiKeyInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // TODO: implement onRequest
    options.headers["X-Api-Key"] = ApiConstant.apiKey;
    handler.next(options);
  }
}
