import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// One cached sources list plus the moment it was written.
///
/// The timestamp lives *inside* the stored value, not beside it under a second
/// key, for two reasons:
///
/// 1. One `put` writes the list and its age together, so they can never
///    disagree. Two keys can: a crash between the writes leaves a list with no
///    timestamp, and every read then needs a guard for that.
/// 2. A `Box<CachedSources>` returns `CachedSources?` from `get`, so reading is
///    type safe. A plain `Box` returns `dynamic` and every read site has to
///    write `(raw as List).cast<Source>()` by hand.
class CachedSources {
  CachedSources({required this.sources, required this.savedAt});

  final List<Source> sources;
  final DateTime savedAt;
}

/// One cached articles list plus the moment it was written.
///
/// See [CachedSources] for why the timestamp is stored this way.
class CachedArticles {
  CachedArticles({required this.articles, required this.savedAt});

  final List<Article> articles;
  final DateTime savedAt;
}
