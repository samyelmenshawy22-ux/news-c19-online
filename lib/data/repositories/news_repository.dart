import 'package:news_app_c19/core/dio_client.dart';
import 'package:news_app_c19/data/services/news_api_service.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// The one place the app asks for news data.
///
/// A ViewModel depends on this contract, never on [NewsApiService] or dio.
/// Today the implementation only forwards to the API service; the layer exists
/// so caching, combining calls, or mapping to domain models later has a home
/// the ViewModels never see.
abstract class NewsRepository {
  /// Shared instance to inject into a ViewModel.
  /// Replace it in tests with a fake repository.
  static NewsRepository instance = NewsRepositoryImpl(
    NewsApiService(DioClient.instance),
  );

  /// Throws an [ApiException] when the call fails.
  Future<List<Source>> getSources(String category);

  /// Throws an [ApiException] when the call fails.
  Future<List<Article>> getNews(String sourceId);
}

/// Serves the data straight from the network.
class NewsRepositoryImpl implements NewsRepository {
  final NewsApiService _newsApiService;

  NewsRepositoryImpl(this._newsApiService);

  @override
  Future<List<Source>> getSources(String category) =>
      _newsApiService.getSources(category);

  @override
  Future<List<Article>> getNews(String sourceId) =>
      _newsApiService.getNews(sourceId);
}
