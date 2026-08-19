import 'package:dio/dio.dart';
import 'package:news_app_c19/core/api_constant.dart';
import 'package:news_app_c19/core/dio_exception_handler.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

class NewsApiService {
  final Dio dio;

  NewsApiService(this.dio);

  Future<List<Source>> getSources(String category) async {
    final requestOptions = RequestOptions(path: ApiConstant.sources);
    try {
      final response = await dio.get(
        requestOptions.path,
        queryParameters: {"category": category},
      );
      final sourceResponse = SourceResponse.fromJson(response.data);
      print(Source.fromJson(response.data));
      return sourceResponse.sources ?? [];
    } catch (e) {
      throw mapDioException(e, requestOptions);
    }
  }

  Future<List<Article>> getNews(String sourceId) async {
    final requestOptions = RequestOptions(path: ApiConstant.topHeadlines);
    try {
      final response = await dio.get(
        requestOptions.path,
        queryParameters: {"sources": sourceId},
      );
      final newsResponse = NewsResponse.fromJson(response.data);
      return newsResponse.articles ?? [];
    } catch (e) {
      throw mapDioException(e, requestOptions);
    }
  }
}
