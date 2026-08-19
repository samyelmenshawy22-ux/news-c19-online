import 'package:dio/dio.dart';
import 'package:news_app_c19/core/api_constant.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import 'api_key_interceptor.dart';

class DioClient {
  static Dio? _dio;

  static Dio get instance {
    _dio ??= _getDio();

    return _dio!;
  }

  static Dio _getDio() {
    final dio = Dio(BaseOptions(baseUrl: ApiConstant.baseUrl));

    dio.interceptors.addAll([
      PrettyDioLogger(requestBody: true, responseBody: true),
      ApiKeyInterceptor(),
    ]);
    return dio;
  }
}
