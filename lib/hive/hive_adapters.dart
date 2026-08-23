import 'package:hive_ce/hive_ce.dart';
import 'package:news_app_c19/data/local/cache_models.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// The single list of every type Hive is allowed to store.
///
/// Hive only knows how to write `int`, `String`, `List`, `Map` and friends. For
/// our own classes it needs a `TypeAdapter`: the object that turns a `Source`
/// into bytes and back. `@GenerateAdapters` writes those adapters for us, so no
/// model needs `@HiveType` / `@HiveField` annotations sprinkled through it.
///
/// Two rules this list follows:
///
/// - [Source] is here even though no box ever stores a bare `Source`. An
///   `Article` has a `Source? source` field, and a nested type needs its own
///   adapter. Forgetting it is a *runtime* "unknown type" error on the first
///   write, not a compile error.
/// - `SourceResponse` and `NewsResponse` are deliberately absent. They are
///   transport envelopes that only exist between `dio` and the API service;
///   nothing caches them, and an unused adapter burns a type id forever.
///
/// Running `dart run build_runner build --delete-conflicting-outputs` produces
/// three files next to this one, all of which are committed:
///
/// - `hive_adapters.g.dart`   — the adapters themselves.
/// - `hive_registrar.g.dart`  — `Hive.registerAdapters()`, which registers all
///                              of them in one call.
/// - `hive_adapters.g.yaml`   — the schema, pinning each field to a number.
///                              Losing it renumbers the fields and turns every
///                              already-cached record into garbage.
@GenerateAdapters([
  AdapterSpec<Source>(),
  AdapterSpec<Article>(),
  AdapterSpec<CachedSources>(),
  AdapterSpec<CachedArticles>(),
])
part 'hive_adapters.g.dart';
