import 'package:dio/dio.dart';
import 'package:news_app_c19/core/network/api_constants.dart';
import 'package:news_app_c19/core/network/dio_exception_mapper.dart';
import 'package:news_app_c19/models/article_model.dart';
import 'package:news_app_c19/models/source_model.dart';

class NewsApiService {
  final Dio _dio;

  NewsApiService(this._dio);

  Future<List<SourceModel>> getSources({required String category}) async {
    final requestOptions = RequestOptions(path: ApiConstants.topHeadlinesSources);
    try {
      final response = await _dio.get(
        requestOptions.path,
        queryParameters: {'category': category},
      );
      final sources = response.data['sources'] as List;
      return sources
          .map((json) => SourceModel.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw mapDioException(e, requestOptions);
    }
  }

  Future<List<ArticleModel>> getTopHeadlines({required String sourceId}) async {
    final requestOptions = RequestOptions(path: ApiConstants.topHeadlines);
    try {
      final response = await _dio.get(
        requestOptions.path,
        queryParameters: {'sources': sourceId},
      );
      final articles = response.data['articles'] as List;
      return articles
          .map((json) => ArticleModel.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw mapDioException(e, requestOptions);
    }
  }
}
