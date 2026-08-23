import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/local/news_local_data_source.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/data/services/news_api_service.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// Counts calls so a test can prove the network was *not* touched.
class _FakeNewsApiService implements NewsApiService {
  List<Source> sources = [];
  List<Article> articles = [];
  ApiException? error;
  int sourcesCalls = 0;
  int newsCalls = 0;

  /// The real class exposes a `dio` field. Nothing here uses it.
  @override
  Dio get dio => throw UnimplementedError();

  @override
  Future<List<Source>> getSources(String category) async {
    sourcesCalls++;
    if (error != null) throw error!;
    return sources;
  }

  @override
  Future<List<Article>> getNews(String sourceId) async {
    newsCalls++;
    if (error != null) throw error!;
    return articles;
  }
}

/// A Map instead of a database. The repository only knows the contract, so its
/// caching policy can be tested with no Hive anywhere in sight.
class _FakeNewsLocalDataSource implements NewsLocalDataSource {
  final Map<String, List<Source>> savedSources = {};
  final Map<String, List<Article>> savedArticles = {};

  /// Keys the fake reports as fresh. Anything stored but not listed here is
  /// present-but-stale, which is the interesting third case.
  final Set<String> freshKeys = {};

  @override
  Future<void> saveSources(String category, List<Source> sources) async =>
      savedSources[category] = sources;

  @override
  Future<List<Source>?> readSources(String category) async =>
      savedSources[category];

  @override
  bool hasFreshSources(String category) => freshKeys.contains(category);

  @override
  Future<void> saveArticles(String sourceId, List<Article> articles) async =>
      savedArticles[sourceId] = articles;

  @override
  Future<List<Article>?> readArticles(String sourceId) async =>
      savedArticles[sourceId];

  @override
  bool hasFreshArticles(String sourceId) => freshKeys.contains(sourceId);

  @override
  Future<void> evictExpired() async {}

  @override
  Future<void> clear() async {
    savedSources.clear();
    savedArticles.clear();
    freshKeys.clear();
  }
}

void main() {
  late _FakeNewsApiService api;
  late _FakeNewsLocalDataSource local;
  late NewsRepositoryImpl repository;

  setUp(() {
    api = _FakeNewsApiService();
    local = _FakeNewsLocalDataSource();
    repository = NewsRepositoryImpl(api, local);
  });

  group('getSources', () {
    test('a fresh cache is served without touching the network', () async {
      local.savedSources['general'] = [Source(id: 'cached')];
      local.freshKeys.add('general');

      final result = await repository.getSources('general');

      expect(result.single.id, 'cached');
      expect(api.sourcesCalls, 0);
    });

    test('a cold cache does not short-circuit', () async {
      // Nothing stored at all: hasFreshSources is false, so we must go out.
      api.sources = [Source(id: 'bbc-news')];

      final result = await repository.getSources('general');

      expect(result.single.id, 'bbc-news');
      expect(api.sourcesCalls, 1);
    });

    test('a stale cache goes to the network and writes through', () async {
      local.savedSources['general'] = [Source(id: 'old')];
      // present, but not listed as fresh
      api.sources = [Source(id: 'new')];

      final result = await repository.getSources('general');

      expect(result.single.id, 'new');
      expect(api.sourcesCalls, 1);
      expect(local.savedSources['general']!.single.id, 'new');
    });

    test('a failed call falls back to the cache', () async {
      local.savedSources['general'] = [Source(id: 'cached')];
      api.error = const ApiException('No internet connection.');

      final result = await repository.getSources('general');

      expect(result.single.id, 'cached');
    });

    test('a failed call serves the cache at any age', () async {
      // Explicitly stale — offline, two-day-old sources still beat an error.
      local.savedSources['general'] = [Source(id: 'ancient')];
      api.error = const ApiException('No internet connection.');

      final result = await repository.getSources('general');

      expect(result.single.id, 'ancient');
    });

    test('a failed call with nothing cached rethrows', () async {
      api.error = const ApiException('No internet connection.');

      await expectLater(
        repository.getSources('general'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'No internet connection.',
          ),
        ),
      );
    });
  });

  group('getNews', () {
    test('a fresh cache is served without touching the network', () async {
      local.savedArticles['bbc-news'] = [Article(title: 'Cached')];
      local.freshKeys.add('bbc-news');

      final result = await repository.getNews('bbc-news');

      expect(result.single.title, 'Cached');
      expect(api.newsCalls, 0);
    });

    test('a cold cache does not short-circuit', () async {
      api.articles = [Article(title: 'Fresh')];

      final result = await repository.getNews('bbc-news');

      expect(result.single.title, 'Fresh');
      expect(api.newsCalls, 1);
    });

    test('a stale cache goes to the network and writes through', () async {
      local.savedArticles['bbc-news'] = [Article(title: 'Old')];
      api.articles = [Article(title: 'New')];

      final result = await repository.getNews('bbc-news');

      expect(result.single.title, 'New');
      expect(local.savedArticles['bbc-news']!.single.title, 'New');
    });

    test('a failed call falls back to the cache', () async {
      local.savedArticles['bbc-news'] = [Article(title: 'Cached')];
      api.error = const ApiException('No internet connection.');

      final result = await repository.getNews('bbc-news');

      expect(result.single.title, 'Cached');
    });

    test('a failed call with nothing cached rethrows', () async {
      api.error = const ApiException('Server error.');

      await expectLater(
        repository.getNews('bbc-news'),
        throwsA(isA<ApiException>()),
      );
    });
  });

  test('each key caches independently', () async {
    api.sources = [Source(id: 'bbc-news')];
    await repository.getSources('general');
    api.sources = [Source(id: 'espn')];
    await repository.getSources('sports');

    expect(local.savedSources['general']!.single.id, 'bbc-news');
    expect(local.savedSources['sports']!.single.id, 'espn');
  });
}
