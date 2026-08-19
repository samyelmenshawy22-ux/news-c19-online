import 'package:dio/dio.dart';
import 'package:news_app_c19/core/api_constant.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/dio_exception_handler.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// Talks to News API and returns plain models.
///
/// It never returns a [Response] and never throws a [DioException]: callers get
/// a `List<...>` or an [ApiException]. Only a repository talks to this class.
class NewsApiService {
  final Dio dio;

  NewsApiService(this.dio);

  Future<List<Source>> getSources(String category) async {
    try {
      final response = await dio.get(
        ApiConstant.sources,
        queryParameters: {"category": category},
      );
      final sourceResponse = SourceResponse.fromJson(response.data);
      return sourceResponse.sources ?? [];
    } catch (e) {
      throw mapApiException(e);
    }
  }

  Future<List<Article>> getNews(String sourceId) async {
    try {
      final response = await dio.get(
        ApiConstant.topHeadlines,
        queryParameters: {"sources": sourceId},
      );
      final newsResponse = NewsResponse.fromJson(response.data);
      return newsResponse.articles ?? [];
    } catch (e) {
      throw mapApiException(e);
    }
  }
}
