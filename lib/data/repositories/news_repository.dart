import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/local/news_local_data_source.dart';
import 'package:news_app_c19/data/services/news_api_service.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// The one place the app asks for news data.
///
/// A ViewModel depends on this contract, never on [NewsApiService], on
/// [NewsLocalDataSource], or on dio. It asks for news; where the news came
/// from — the network or last hour's cache — is this layer's business.
///
/// The implementation is registered in `setupServiceLocator()`; ask for it with
/// `getIt<NewsRepository>()`.
abstract class NewsRepository {
  /// Throws an [ApiException] when the call fails and nothing is cached.
  Future<List<Source>> getSources(String category);

  /// Throws an [ApiException] when the call fails and nothing is cached.
  Future<List<Article>> getNews(String sourceId);
}

/// Combines the network and the local cache.
///
/// Both methods follow the same four-branch policy:
///
/// 1. **Fresh cache wins.** Within the TTL we return what we stored and never
///    touch the network at all.
/// 2. **Otherwise ask the API**, and write the answer through to the cache.
/// 3. **If the call fails, fall back to the cache at any age.** Two-day-old
///    headlines beat an error screen when the phone is offline.
/// 4. **Cold cache and no network: rethrow.** There is genuinely nothing to
///    show, so the caller gets its [ApiException] and shows "try again".
class NewsRepositoryImpl implements NewsRepository {
  NewsRepositoryImpl(this._newsApiService, this._localDataSource);

  final NewsApiService _newsApiService;
  final NewsLocalDataSource _localDataSource;

  @override
  Future<List<Source>> getSources(String category) async {
    if (_localDataSource.hasFreshSources(category)) {
      final cached = await _localDataSource.readSources(category);
      if (cached != null) return cached;
    }

    try {
      final fresh = await _newsApiService.getSources(category);
      await _localDataSource.saveSources(category, fresh);
      return fresh;
    } on ApiException {
      // `on ApiException` rather than a bare catch: the api service converts
      // every dio failure with mapApiException, so this is the only error it
      // can throw. A bare catch would also swallow our own bugs.
      final cached = await _localDataSource.readSources(category);
      if (cached != null) return cached;
      rethrow;
    }
  }

  @override
  Future<List<Article>> getNews(String sourceId) async {
    if (_localDataSource.hasFreshArticles(sourceId)) {
      final cached = await _localDataSource.readArticles(sourceId);
      if (cached != null) return cached;
    }

    try {
      final fresh = await _newsApiService.getNews(sourceId);
      await _localDataSource.saveArticles(sourceId, fresh);
      return fresh;
    } on ApiException {
      final cached = await _localDataSource.readArticles(sourceId);
      if (cached != null) return cached;
      rethrow;
    }
  }
}
