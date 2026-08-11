import 'package:dio/dio.dart';
import 'package:news_app_c19/core/network/api_constants.dart';
import 'package:news_app_c19/models/article_model.dart';
import 'package:news_app_c19/models/source_model.dart';

class NewsApiService {
  final Dio _dio;

  NewsApiService(this._dio);

  Future<List<SourceModel>> getSources({required String category}) async {
    final response = await _dio.get(
      ApiConstants.topHeadlinesSources,
      queryParameters: {'category': category},
    );
    final sources = response.data['sources'] as List;
    return sources
        .map((json) => SourceModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<List<ArticleModel>> getTopHeadlines({required String sourceId}) async {
    final response = await _dio.get(
      ApiConstants.topHeadlines,
      queryParameters: {'sources': sourceId},
    );
    final articles = response.data['articles'] as List;
    return articles
        .map((json) => ArticleModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }
}
