import 'package:hive_ce/hive_ce.dart';
import 'package:news_app_c19/data/local/cache_models.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// The cache side of the data layer.
///
/// A repository depends on this contract, never on a Hive [Box]. That is what
/// lets the repository's own tests run with a `Map`-backed fake and no database
/// at all, and what would let us swap Hive for sqflite later without touching a
/// single line above this file.
///
/// Writes are best-effort *by contract*: a failing write must never turn a
/// successful network call into an error, so implementations swallow their own
/// storage errors and return normally.
abstract class NewsLocalDataSource {
  Future<void> saveSources(String category, List<Source> sources);

  /// The cached list, or null when nothing was ever cached for [category].
  ///
  /// Deliberately ignores the TTL: when the network is down, stale news beats
  /// an error screen. Callers that care about age ask [hasFreshSources] first.
  Future<List<Source>?> readSources(String category);

  /// True only when an entry exists **and** is within the TTL.
  ///
  /// Named for the true case on purpose. An `isExpired` that answered false for
  /// a key that was never written would read backwards at the call site: a cold
  /// cache would look "not expired".
  bool hasFreshSources(String category);

  Future<void> saveArticles(String sourceId, List<Article> articles);

  /// See [readSources].
  Future<List<Article>?> readArticles(String sourceId);

  /// See [hasFreshSources].
  bool hasFreshArticles(String sourceId);

  /// Housekeeping: drops every past-TTL entry from both caches so they cannot
  /// grow without bound.
  Future<void> evictExpired();

  /// Wipes both caches. Used by tests, and by a future "clear cache" setting.
  Future<void> clear();
}

/// Stores the cache in two Hive boxes.
///
/// One box per kind, each keyed by the id the caller already has: categories
/// (`general`, `sports`, ...) for sources, source ids (`bbc-news`, ...) for
/// articles. A single shared box would have to be a `Box<dynamic>`, which
/// throws away the typed `get` that [CachedSources] exists for.
///
/// The boxes are constructor parameters rather than opened here, because
/// [Box.get] is synchronous only once the box is already open, and opening is
/// async. Whoever builds the object graph opens them first — see
/// `setupServiceLocator`.
class HiveNewsLocalDataSource implements NewsLocalDataSource {
  HiveNewsLocalDataSource(this._sourcesBox, this._articlesBox);

  static const String sourcesBoxName = 'sources_cache';
  static const String articlesBoxName = 'articles_cache';

  /// How long a cached entry counts as fresh.
  static const Duration ttl = Duration(hours: 1);

  final Box<CachedSources> _sourcesBox;
  final Box<CachedArticles> _articlesBox;

  @override
  Future<void> saveSources(String category, List<Source> sources) async {
    try {
      await _sourcesBox.put(
        category,
        CachedSources(sources: sources, savedAt: DateTime.now()),
      );
    } on HiveError {
      // Best-effort by contract: see NewsLocalDataSource.
    }
  }

  @override
  Future<List<Source>?> readSources(String category) async {
    // The box is typed, so `get` already returns a `CachedSources?`. With a
    // plain `Box` this line would have to be
    //   final raw = _box.get(key); return raw == null ? null : (raw as List).cast<Source>();
    return _sourcesBox.get(category)?.sources;
  }

  @override
  bool hasFreshSources(String category) =>
      _isFresh(_sourcesBox.get(category)?.savedAt);

  @override
  Future<void> saveArticles(String sourceId, List<Article> articles) async {
    try {
      await _articlesBox.put(
        sourceId,
        CachedArticles(articles: articles, savedAt: DateTime.now()),
      );
    } on HiveError {
      // Best-effort by contract: see NewsLocalDataSource.
    }
  }

  @override
  Future<List<Article>?> readArticles(String sourceId) async =>
      _articlesBox.get(sourceId)?.articles;

  @override
  bool hasFreshArticles(String sourceId) =>
      _isFresh(_articlesBox.get(sourceId)?.savedAt);

  @override
  Future<void> evictExpired() async {
    final staleSources = _sourcesBox.keys
        .where((key) => !_isFresh(_sourcesBox.get(key)?.savedAt))
        .toList();
    await _sourcesBox.deleteAll(staleSources);

    final staleArticles = _articlesBox.keys
        .where((key) => !_isFresh(_articlesBox.get(key)?.savedAt))
        .toList();
    await _articlesBox.deleteAll(staleArticles);
  }

  @override
  Future<void> clear() async {
    await _sourcesBox.clear();
    await _articlesBox.clear();
  }

  /// Null means "no entry", which is never fresh.
  static bool _isFresh(DateTime? savedAt) =>
      savedAt != null && DateTime.now().difference(savedAt) <= ttl;
}
