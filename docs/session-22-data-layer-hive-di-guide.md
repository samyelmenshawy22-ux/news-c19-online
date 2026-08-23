# Session 22 — Data Layer, Repository Pattern, Hive CE, Dependency Injection & Singleton

This document explains everything added in this session: what each concept
means, why it exists, and what every line of every changed file does. Read it
alongside the code, not instead of it.

Companion docs: `docs/dio-reference.md` (Dio in depth) and
`docs/session-21-dio-newsapi-guide.md` (how we used Dio in this app). This one
picks up exactly where session 21 stopped.

---

## 1. The big picture

After session 21 the app talked to the network and nothing else. Turn wifi off,
open a category, and you got an error screen — even for a category you had
opened thirty seconds earlier.

This session gives the app a memory, and cleans up how objects find each other.

Four topics, and the one file that is the "answer" to each:

| Topic | File |
|---|---|
| Data layer & repository pattern | `lib/data/repositories/news_repository.dart` |
| Local data source with Hive CE | `lib/data/local/news_local_data_source.dart` |
| Dependency injection with get_it | `lib/core/di/service_locator.dart` |
| Singleton pattern | `lib/core/di/service_locator.dart` + `lib/core/dio_client.dart` |

The data flow is now:

```
tap a category
  -> SourcesViewModel.getSources('general')
       -> NewsRepository.getSources('general')
            -> cached less than 1 hour ago?  -> return it, no network at all
            -> otherwise: NewsApiService     -> GET /v2/top-headlines/sources
                                             -> save to Hive, return it
            -> call failed?                  -> return whatever is cached, at any age
            -> call failed and nothing cached? -> throw ApiException
```

Nothing above the repository changed. The ViewModels, the Cubits, the widgets —
all identical. **That is the point of the repository pattern**, and it is worth
demoing: the exact same caching now works in all three state-management
versions of this screen (`provider`, `cubit`, `cubit_sealed`) without a single
line changing in any of them.

---

## 2. The data layer: who is allowed to talk to whom

A "layer" is just a rule about direction. Ours:

```
  Widget            (categories_details_content.dart)
    | reads state, calls one method
  State holder      (SourcesViewModel / SourcesCubit / SourcesSealedCubit)
    | asks for data
  Repository        (NewsRepository)          <- the only class that decides
    |                        \                    WHERE data comes from
  NewsApiService     NewsLocalDataSource
    | dio                    | Hive
  the internet         the phone's disk
```

Two rules make this useful:

1. **Every arrow points down.** The repository never imports a widget. The api
   service never knows a cache exists.
2. **Each layer depends on the *contract* of the layer below, not the class.**
   `SourcesViewModel` has a field of type `NewsRepository` (an abstract class),
   never `NewsRepositoryImpl`.

### Why bother

Session 21's repository was a pure forwarder:

```dart
// Before
Future<List<Source>> getSources(String category) =>
    _newsApiService.getSources(category);
```

That looked like pointless indirection — and it was, right up until this
session. Because the layer already existed, adding a cache touched **one
file**. No ViewModel, no Cubit, no widget, no test above the repository had to
change. If the ViewModels had been calling `NewsApiService` directly, this
session would have been a six-file rewrite with six sets of broken tests.

That is the whole argument for the repository pattern: it is cheap insurance
you buy before you know what you will need it for.

### The repository pattern in one sentence

> A repository gives the app one honest answer to "get me the sources for this
> category" and keeps the question of *where from* entirely to itself.

---

## 3. `pubspec.yaml`

```yaml
dependencies:
  hive_ce: ^2.19.3
  hive_ce_flutter: ^2.3.4
  get_it: ^9.2.1

dev_dependencies:
  hive_ce_generator: ">=1.11.2 <1.11.3"
  build_runner: ^2.5.4
```

- **`hive_ce`** — the database itself. Pure Dart, no native dependency. "CE"
  means Community Edition: the original `hive` package stopped being
  maintained, and `hive_ce` is the continuation. When you read a Hive tutorial
  online it is almost certainly about the old package; the concepts are
  identical, the package names differ.
- **`hive_ce_flutter`** — adds `Hive.initFlutter()`, which knows where an app is
  allowed to write files on Android, iOS, Windows, etc. It pulls in
  `path_provider` for you, which is why we do **not** list `path_provider`
  ourselves.
- **`get_it`** — the service locator. ~1 file of API surface, no code
  generation, no `BuildContext` needed.
- **`hive_ce_generator` + `build_runner`** — dev-only. They read your code and
  write the `TypeAdapter` classes for you. They are not shipped in the app.

Note the odd constraint on `hive_ce_generator`. Version 1.11.3 depends on
`analyzer ^14`, which needs `meta ^1.18.3`, but `flutter_test` from the current
Flutter SDK pins `meta` to exactly `1.18.0`. Pub cannot satisfy both, so we pin
one version lower. This is a completely normal thing to hit; the error message
from `flutter pub get` tells you the exact package and the exact fix.

---

## 4. Hive: what it is

Hive is a **key-value database**. Think of it as a `Map` that survives the app
being closed.

```dart
box.put('general', someValue);
final value = box.get('general');   // still there after a restart
```

The container is called a **box**. One box is one file on disk. Keys are
strings or ints; values are whatever Hive knows how to write.

Out of the box (no pun intended) Hive knows: `int`, `double`, `String`, `bool`,
`List`, `Map`, `DateTime`, `Uint8List`. It does **not** know what a `Source` is.
To store one you must give Hive a **TypeAdapter**: an object that knows how to
turn a `Source` into bytes and back.

### 4.1 Writing adapters by hand — the old way

Classic Hive made you annotate every model:

```dart
@HiveType(typeId: 0)
class Source {
  @HiveField(0) String? id;
  @HiveField(1) String? name;
  @HiveField(2) String? description;
  // ... one annotation per field, forever
}
```

Two problems. First, it is noise in a model that already has enough of it.
Second, it only works on classes *you* own — you cannot annotate a class from a
package.

### 4.2 `@GenerateAdapters` — what we actually used

`lib/hive/hive_adapters.dart`:

```dart
@GenerateAdapters([
  AdapterSpec<Source>(),
  AdapterSpec<Article>(),
  AdapterSpec<CachedSources>(),
  AdapterSpec<CachedArticles>(),
])
part 'hive_adapters.g.dart';
```

One list, in one file, naming every type Hive is allowed to store. The models
themselves stay completely clean — go look at `lib/models/sources_response.dart`
and notice there is not a single Hive import in it.

Three rules that matter:

- **`Source` must be in the list even though no box stores a bare `Source`.**
  An `Article` has a `Source? source` field. A nested type needs its own
  adapter. Leave it out and the app compiles fine and then throws at runtime on
  the first write: *"Cannot write, unknown type: Source"*. There is a test
  specifically for this — see §8.
- **`SourceResponse` and `NewsResponse` are deliberately absent.** They are
  transport envelopes that exist for about two milliseconds between dio and the
  api service. Nothing caches them, and every adapter permanently consumes a
  type id.
- **`part` — not `import`.** The generated file is a *part of* this file, which
  is how the generator is allowed to add code into the same library.

### 4.3 What `build_runner` produced

```
dart run build_runner build --delete-conflicting-outputs
```

Three files appear in `lib/hive/`. **All three are committed to git.**

**`hive_adapters.g.dart`** — the adapters. Worth actually reading:

```dart
class SourceAdapter extends TypeAdapter<Source> {
  @override
  final typeId = 0;

  @override
  Source read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Source(
      id: fields[0] as String?,
      name: fields[1] as String?,
      // ...
    );
  }

  @override
  void write(BinaryWriter writer, Source obj) {
    writer
      ..writeByte(7)        // how many fields follow
      ..writeByte(0)        // field number 0 ...
      ..write(obj.id)       // ... is the id
      ..writeByte(1)
      ..write(obj.name);
      // ...
  }
}
```

Notice each field is written as **a number, then a value**. Not a name. That is
why the database file stays small, and it is also the source of the one real
trap in Hive — see §4.4.

**`hive_registrar.g.dart`** — saves you from registering adapters one by one:

```dart
extension HiveRegistrar on HiveInterface {
  void registerAdapters() {
    registerAdapter(ArticleAdapter());
    registerAdapter(CachedArticlesAdapter());
    registerAdapter(CachedSourcesAdapter());
    registerAdapter(SourceAdapter());
  }
}
```

It is an **extension method**, which has one practical consequence: if you
forget `import 'package:news_app_c19/hive/hive_registrar.g.dart';`, the call
`Hive.registerAdapters()` simply does not resolve, and the error message says
*"The method 'registerAdapters' isn't defined for the type 'HiveInterface'"* —
it never mentions a missing import. Remember this one; it costs people an hour.

**`hive_adapters.g.yaml`** — the schema:

```yaml
nextTypeId: 4
types:
  Source:
    typeId: 0
    nextIndex: 7
    fields:
      id: {index: 0}
      name: {index: 1}
      ...
```

This is the memory of which field got which number. **Committing this file is
not optional.** If you delete it and regenerate, the numbers can change, and
every already-cached record on every user's phone decodes into the wrong fields.

### 4.4 Adding a field is safe. Renaming one is not.

- **Add a field** → the generator gives it the next free index. Records written
  before the change simply have nothing at that index, and it reads back as
  `null`. Old data still works. (If you add a **non-nullable** field, give it a
  constructor default, or old records will try to put `null` into it.)
- **Rename a field** → the generator sees a field it has never met and a field
  that has vanished. It gives the new name a new index. Everything already
  stored under the old index becomes unreachable. To actually rename, edit the
  key in `hive_adapters.g.yaml` by hand *before* regenerating.

In this repo, where the models get edited every session, this is the single
most likely thing to break. If cached data starts coming back empty after a
model change, this is your first suspect.

---

## 5. `lib/data/local/cache_models.dart`

```dart
class CachedSources {
  CachedSources({required this.sources, required this.savedAt});

  final List<Source> sources;
  final DateTime savedAt;
}
```

A cache entry has to remember **when** it was written, otherwise "is this still
fresh?" is unanswerable. There were two ways to do that.

**The way we did not do it** — a second key beside the first:

```dart
_box.put('sources:general', sources);
_box.put('sources:general:_ts', DateTime.now().millisecondsSinceEpoch);
```

Then reading looks like this:

```dart
final raw = _box.get('sources:general');        // static type: dynamic
if (raw == null) return null;
return (raw as List).cast<Source>();            // the cast is on you
```

Three things wrong with it:

1. **Two writes that can disagree.** Crash between them and you have a list
   with no timestamp, or a timestamp with no list. Every read site then needs a
   guard for a state that should be impossible.
2. **`dynamic` everywhere.** An untyped `Box` gives back `dynamic`. You know the
   elements are `Source`s; the analyzer does not. So every read hand-writes
   `(raw as List).cast<Source>()`. (`.cast` is lazy and throws later, on element
   access; `List<Source>.from(raw)` copies now and throws here. Neither is
   pleasant.)
3. **The key naming convention is the only documentation.**

**The way we did do it** — put the timestamp *inside* the value. Then the box
can be typed:

```dart
final Box<CachedSources> _sourcesBox;
...
_sourcesBox.get(category)?.sources     // already List<Source>. No cast.
```

One atomic write. A real Dart type instead of a naming convention. And the cast
did not disappear — it moved into generated code you never have to look at:

```dart
// from hive_adapters.g.dart
return CachedSources(
  sources: (fields[0] as List).cast<Source>(),   // written for you
  savedAt: fields[1] as DateTime,
);
```

**The lesson generalises beyond Hive:** when you find yourself keeping two
things in sync by convention, that is usually one thing wearing a disguise.

---

## 6. `lib/data/local/news_local_data_source.dart`

### 6.1 Why there is an abstract class here at all

```dart
abstract class NewsLocalDataSource {
  Future<void> saveSources(String category, List<Source> sources);
  Future<List<Source>?> readSources(String category);
  bool hasFreshSources(String category);
  // ...
}

class HiveNewsLocalDataSource implements NewsLocalDataSource { ... }
```

The repository depends on the abstract class. That buys two things:

- The repository's tests use a `Map`-backed fake and never open a database.
  Look at how short `test/data/repositories/news_repository_test.dart` is —
  that is the payoff.
- Swapping Hive for sqflite later means writing one new class. Nothing above
  this file would notice.

### 6.2 `hasFreshSources`, not `isExpired`

```dart
/// True only when an entry exists **and** is within the TTL.
bool hasFreshSources(String category);
```

This looks like bikeshedding. It is not. Consider the alternative:

```dart
// If we had named it isExpired, the repository would read:
if (!localDataSource.isExpired(category)) {
  // use the cache
}
```

Now: what should `isExpired('a-category-never-opened-before')` return? There is
no entry, so it is not expired — `false`. Which means the code above walks
*into* the "use the cache" branch for a cache that is empty. It still works,
because the next line finds `null` and falls through, but anyone reading it has
to work that out.

Named positively, the cold-cache case is obviously correct: nothing stored,
nothing fresh, `false`, go to the network. There is a test named *"a cold cache
does not short-circuit"* that exists only to pin this down.

### 6.3 Why reads ignore the TTL

```dart
/// Deliberately ignores the TTL: when the network is down, stale news beats
/// an error screen.
Future<List<Source>?> readSources(String category);
```

Freshness and existence are separate questions, so they are separate methods.
The repository asks "is it fresh?" when deciding whether to skip the network,
and asks "is there anything at all?" when the network has already failed. If
`readSources` silently returned `null` for stale data, the offline fallback
would be impossible.

### 6.4 Why writes swallow their errors

```dart
Future<void> saveSources(String category, List<Source> sources) async {
  try {
    await _sourcesBox.put(category, CachedSources(...));
  } on HiveError {
    // Best-effort by contract: see NewsLocalDataSource.
  }
}
```

We just successfully fetched the news. If writing a *copy* of it to disk fails
— disk full, corrupt box — the user should still see their news. Turning a
successful call into an error screen because the optional optimisation failed
would be absurd. This is a deliberate contract, documented on the abstract
class, not an accidental empty catch.

### 6.5 Two time horizons, not one

```dart
static const Duration ttl = Duration(hours: 1);        // "can I skip the network?"
static const Duration retention = Duration(days: 7);   // "is this just taking up space?"
```

This is the subtlest decision in the file, and it is worth the paragraph.

`evictExpired()` runs once at startup so the boxes cannot grow forever.
The obvious implementation deletes everything past the TTL — and it is wrong.
The offline fallback (branch 3 of the policy table) works by serving cached
data **at any age**. If startup eviction deleted everything over an hour old,
the offline demo would only work for an hour after the last successful fetch,
and then silently start showing error screens.

So there are two separate questions with two separate answers:

- **Freshness (`ttl`, 1 hour)** — decides whether to skip the network. Past it,
  we go and fetch.
- **Retention (`retention`, 7 days)** — decides when the entry is so old that
  nobody would want it even offline. Past it, we reclaim the disk.

Between the two, an entry is useless for a normal load and still valuable when
the phone has no signal. There is a test named *"evictExpired keeps
stale-but-usable entries"* that exists purely to keep these two horizons from
collapsing back into one.

It is also why the eviction call in `setupServiceLocator()` can be
fire-and-forget:

```dart
unawaited(getIt<NewsLocalDataSource>().evictExpired());
```

It runs alongside the first screen's reads. That would be a race if it evicted
on the TTL — a read might or might not find its entry. Evicting on the
retention horizon means the only entries it can delete out from under a read
are ones nothing would have wanted anyway.

### 6.6 Two boxes, keyed by the id you already have

```dart
static const String sourcesBoxName = 'sources_cache';   // key = category id
static const String articlesBoxName = 'articles_cache'; // key = source id
```

Two boxes rather than one shared box with prefixed keys
(`'sources:general'`, `'articles:bbc-news'`), for a concrete reason: a box that
holds two different value types has to be `Box<dynamic>`, which throws away the
typed `get` that §5 was all about. Two typed boxes, plain keys, no prefixes to
parse.

### 6.7 The sync/async asymmetry

```dart
bool hasFreshSources(String category);              // sync
Future<List<Source>?> readSources(String category); // async
```

Both hit the same already-open, synchronous Hive box, so why is one a `Future`?

Because they are asked for different reasons. `readSources` is a data read, and
data reads are exactly the thing a future implementation might make genuinely
async (a file, sqflite, a server). Keeping it a `Future` now means swapping the
implementation later changes nothing above it. `hasFreshSources` is a cheap
metadata peek that the repository wants to branch on without an `await`
in the middle of an `if`.

---

## 7. `lib/data/repositories/news_repository.dart`

The whole session, in one method:

```dart
@override
Future<List<Source>> getSources(String category) async {
  // 1. Fresh cache wins outright — no network call at all.
  if (_localDataSource.hasFreshSources(category)) {
    final cached = await _localDataSource.readSources(category);
    if (cached != null) return cached;
  }

  try {
    // 2. Otherwise ask the API, and write the answer through.
    final fresh = await _newsApiService.getSources(category);
    await _localDataSource.saveSources(category, fresh);
    return fresh;
  } on ApiException {
    // 3. Failed: serve the cache at any age.
    final cached = await _localDataSource.readSources(category);
    if (cached != null) return cached;
    rethrow; // 4. Cold cache and no network: there is genuinely nothing.
  }
}
```

### The four branches

| Situation | What happens | Network hit? |
|---|---|---|
| Cached less than 1 hour ago | return the cached list | **no** |
| Cached, but older than 1 hour | fetch, save, return fresh | yes |
| Fetch failed, something cached (any age) | return the cached list | tried |
| Fetch failed, nothing cached | `rethrow` → error screen | tried |

This policy is called **cache-first-with-fallback**. It is not the only sane
one. The main alternative, **network-first**, drops branch 1: always ask the
API, use the cache only when the call fails. Network-first shows fresher data;
cache-first is faster and uses less data. Note that with strict network-first
the TTL would do nothing at all on the read path, which is a good reason to be
suspicious of any codebase whose "1 hour cache" never actually checks the hour.

### `on ApiException`, not `catch (e)`

```dart
} on ApiException {
```

`NewsApiService` wraps every failure with `mapApiException`, so `ApiException`
is genuinely the only thing it can throw. A bare `catch` would also catch our
own bugs — a null dereference in the mapping code, say — and quietly serve
stale data instead of crashing loudly. Catch the errors you expect; let the
ones you did not expect through.

### What was deleted

```dart
// Gone:
static NewsRepository instance = NewsRepositoryImpl(
  NewsApiService(DioClient.instance),
);
```

This was a **public mutable static field** — a global variable. Any code
anywhere could overwrite it, and three of our own tests did exactly that. §9
covers why. It was deleted rather than deprecated: the analyzer then handed us
the complete migration list as compile errors, exactly nine of them.

---

## 8. Testing the data layer

### 8.1 `test/data/local/news_local_data_source_test.dart` — the only real database

```dart
setUpAll(() async {
  tempDir = Directory.systemTemp.createTempSync('news_app_hive_test');
  Hive.init(tempDir.path);
  Hive.registerAdapters();
  sourcesBox = await Hive.openBox<CachedSources>('test_sources');
  // ...
});
```

Four things here bite people:

- **`Hive.init(path)`, not `Hive.initFlutter()`.** `initFlutter` asks
  `path_provider` for the documents directory, and `path_provider` is a plugin
  with no platform channel under `flutter test`. You get a
  `MissingPluginException`. In tests you supply the path yourself.
- **`registerAdapters()` goes in `setUpAll`, once per file.** A second call
  throws *"There is already a TypeAdapter for typeId"*.
- **`Hive.close()` before deleting the temp directory**, or on Windows the
  delete fails because Hive still holds the files open.
- **Each test file needs its own temp directory.** `flutter test` runs files in
  parallel isolates; two files sharing a path collide on lock files.

The assertion that earns its keep:

```dart
test('round-trips an article with a nested source', () async {
  await dataSource.saveArticles('bbc-news', [
    Article(title: 'Headline', source: Source(id: 'bbc-news', name: 'BBC News')),
  ]);

  final read = await dataSource.readArticles('bbc-news');

  expect(read!.single.source!.name, 'BBC News');
});
```

Delete `AdapterSpec<Source>()` from `hive_adapters.dart`, regenerate, and this
is the test that goes red. Without it, the mistake ships and surfaces on a
user's phone.

Age is faked by writing the envelope directly — never by sleeping:

```dart
await sourcesBox.put(
  'general',
  CachedSources(
    sources: [Source(id: 'bbc-news')],
    savedAt: DateTime.now().subtract(const Duration(hours: 2)),
  ),
);
```

### 8.2 `test/data/repositories/news_repository_test.dart` — no database at all

Two hand-rolled fakes (this repo does not use mockito; hand-rolled fakes are
the house style and they read better in a teaching context):

```dart
class _FakeNewsApiService implements NewsApiService {
  int sourcesCalls = 0;                        // lets a test prove "never called"
  ApiException? error;

  @override
  Dio get dio => throw UnimplementedError();   // the real class exposes it; nothing here uses it

  @override
  Future<List<Source>> getSources(String category) async {
    sourcesCalls++;
    if (error != null) throw error!;
    return sources;
  }
  // ...
}
```

`sourcesCalls` is the interesting one — it is how you assert an *absence*:

```dart
test('a fresh cache is served without touching the network', () async {
  local.savedSources['general'] = [Source(id: 'cached')];
  local.freshKeys.add('general');

  final result = await repository.getSources('general');

  expect(result.single.id, 'cached');
  expect(api.sourcesCalls, 0);        // <- the actual claim
});
```

The fake local data source keeps a `freshKeys` set separate from its storage
`Map`, so a test can express **present but stale** — the state that drives
branches 2 and 3 of the policy table.

---

## 9. Dependency injection with get_it

### 9.1 The problem it solves

`SourcesViewModel` needs a `NewsRepository`. That repository needs a
`NewsApiService` and a `NewsLocalDataSource`. Those need a `Dio` and two Hive
boxes. Without DI, the ViewModel has to build all of it:

```dart
SourcesViewModel()
  : _newsRepository = NewsRepositoryImpl(
      NewsApiService(DioClient.instance),
      HiveNewsLocalDataSource(box1, box2),   // and where do these come from?
    );
```

Now the ViewModel — a class about loading indicators — knows the entire
architecture of the app. Change any constructor down there and you edit up
here.

**Dependency injection** is the idea that an object should be *handed* what it
needs instead of constructing it. There are two common ways to do the handing,
and this repo uses both, on purpose:

- **Constructor injection** — pass it in as a parameter. The clearest form: you
  can see every dependency in the signature.
- **Service locator** — a global registry you ask by type. Convenient when
  something deep in a widget tree needs a dependency and threading it through
  every constructor would be tedious.

### 9.2 `lib/core/di/service_locator.dart`

```dart
final GetIt getIt = GetIt.instance;

Future<void> setupServiceLocator() async {
  final sourcesBox = await Hive.openBox<CachedSources>(...);
  final articlesBox = await Hive.openBox<CachedArticles>(...);
  getIt
    ..registerSingleton<Box<CachedSources>>(sourcesBox)
    ..registerSingleton<Box<CachedArticles>>(articlesBox);

  getIt
    ..registerLazySingleton<Dio>(() => DioClient.instance)
    ..registerLazySingleton<NewsApiService>(() => NewsApiService(getIt<Dio>()))
    ..registerLazySingleton<NewsLocalDataSource>(
      () => HiveNewsLocalDataSource(
        getIt<Box<CachedSources>>(),
        getIt<Box<CachedArticles>>(),
      ),
    )
    ..registerLazySingleton<NewsRepository>(
      () => NewsRepositoryImpl(
        getIt<NewsApiService>(),
        getIt<NewsLocalDataSource>(),
      ),
    );

  unawaited(getIt<NewsLocalDataSource>().evictExpired());
}
```

Read the registrations as a sentence: *"when someone asks for a
`NewsRepository`, build a `NewsRepositoryImpl` out of whatever is registered as
a `NewsApiService` and a `NewsLocalDataSource`."* Nobody outside this file ever
names `NewsRepositoryImpl`.

Note `registerLazySingleton<NewsRepository>` — the **type argument is the
abstract class**, the *value* is the implementation. That is what makes a test
able to register a fake under the same type.

### 9.3 The three registration kinds

| Call | When the object is built | How many exist | Used here for |
|---|---|---|---|
| `registerSingleton<T>(instance)` | now, by you | one | the two Hive boxes |
| `registerLazySingleton<T>(factory)` | on first `getIt<T>()` | one | dio, api service, data source, repository |
| `registerFactory<T>(factory)` | on **every** `getIt<T>()` | a new one each time | nothing — see below |

**Why the boxes use eager `registerSingleton`:** `Hive.openBox` is `async`, and
a lazy factory is a plain synchronous function. You cannot `await` inside one.
The alternatives (`registerSingletonAsync` + `allReady()`, or an
`await _ensureOpen()` at the top of every data-source method) add machinery for
an app that needs the cache on its very first screen anyway.

**Why everything else is lazy:** it costs nothing until something asks. If a
user never opens a category, no dio is ever constructed.

**Why `registerFactory` is unused, and the warning that goes with it:**

```dart
//   getIt.registerFactory<NewsCubit>(() => NewsCubit());
//
// registerLazySingleton would be *wrong* for a cubit: every tab would share
// one instance, and the first close() would kill it for all of them.
```

The cubits and ViewModels here are created by the widget tree
(`ChangeNotifierProvider` / `BlocProvider`), which already gives each tab its
own and disposes it when the tab is destroyed. If you ever do resolve a
state holder from a container, it must be `registerFactory`. Registering a
`Cubit` as a lazy singleton is a classic bug: open a tab, close it, its
`close()` runs, and now every other tab has a dead cubit.

### 9.4 The one-line change in six files

```dart
// Before
SourcesViewModel({NewsRepository? newsRepository})
  : _newsRepository = newsRepository ?? NewsRepository.instance;

// After
SourcesViewModel({NewsRepository? newsRepository})
  : _newsRepository = newsRepository ?? getIt<NewsRepository>();
```

This is constructor injection **and** a service locator, and the `??` is what
makes the combination work. `getIt<NewsRepository>()` is only evaluated when the
parameter is null. So:

- The app passes nothing → the container supplies the shared repository.
- A test passes a fake → the container is never touched at all.

That second point is why **not one of the six unit tests needed editing** in
this session. They already passed fakes through the constructor. Verify it
yourself: `git show` the commit and note that `sources_view_model_test.dart` is
not in it.

### 9.5 The three widget tests

These could not use constructor injection, because the object under test is a
widget that builds its own ViewModel internally. Before, they reached for the
global:

```dart
// Before
setUp(() {
  realRepository = NewsRepository.instance;   // save the real one
  fake = _FakeNewsRepository();
  NewsRepository.instance = fake;             // overwrite the global
});
tearDown(() => NewsRepository.instance = realRepository);   // put it back
```

After:

```dart
setUp(() async {
  await getIt.reset();
  fake = _FakeNewsRepository();
  getIt.registerSingleton<NewsRepository>(fake);
});
tearDown(() async => getIt.reset());
```

The save-and-restore dance is gone, because there is nothing to restore: tests
never call `setupServiceLocator()`, so no real repository was ever registered.
`reset()` returns a `Future` and must be awaited.

Also worth noticing: **these tests open no database.** With a fake repository
registered, `NewsRepositoryImpl`, `HiveNewsLocalDataSource` and both boxes are
never constructed. Layering is what makes that possible.

Two get_it features you will see in other codebases:

- **`getIt.allowReassignment = true`** lets you re-register without resetting.
  Convenient, but it also hides genuine double-registration bugs. We prefer the
  explicit reset.
- **`pushNewScope()` / `popScope()`** shadows an existing graph instead of
  replacing it — the right tool when there *is* a base graph and you want to
  override one thing (an integration test that runs the real
  `setupServiceLocator()` and swaps only the api service). Here there is no base
  graph, so `reset()` is the simpler correct answer.

---

## 10. The singleton pattern

A **singleton** is a class with exactly one instance for the lifetime of the
app. Useful when the thing is expensive (an HTTP client with connection pools)
or must be shared (a database handle).

This repo now contains four different ways of getting one, and comparing them
is the actual lesson.

### 10.1 Hand-rolled, lazy — `lib/core/dio_client.dart`

```dart
class DioClient {
  static Dio? _dio;
  static Dio get instance => _dio ??= _getDio();
  static Dio _getDio() { /* base options, interceptors */ }
}
```

- `_dio` is private, and `instance` is a **getter with no setter** — nothing
  outside can replace it.
- `??=` means "assign only if null", so the `Dio` is built on first use and
  reused forever.

This is a legitimate singleton, and this session **kept it**.

### 10.2 Hand-rolled, eager, mutable — the one we deleted

```dart
static NewsRepository instance = NewsRepositoryImpl(...);   // deleted
```

Superficially similar, actually very different:

| | `DioClient.instance` | `NewsRepository.instance` |
|---|---|---|
| Getter or field | getter only — cannot be reassigned | **public mutable field** — anyone can overwrite |
| Lazy | yes | no: built at class-load, even in tests that never use it |
| Swappable in tests | no (never needed) | yes — three tests did exactly that |
| Honest description | a lazy singleton | a global variable in a trench coat |

The mutability is the tell. A "singleton" that any code can reassign at any
moment is not really enforcing one instance — it is enforcing one *name*. And
the fact that our tests had to save it, overwrite it, and restore it is exactly
the pain that DI exists to remove.

### 10.3 Container-managed singleton

```dart
getIt.registerLazySingleton<NewsRepository>(() => NewsRepositoryImpl(...));
```

Same lifetime guarantee as 10.1, with three differences that matter:

- Call sites ask for a **type**, not a class name, so they do not depend on the
  implementation.
- Swapping it in a test is one line, with no mutable global.
- The construction recipe lives in one file instead of being scattered.

### 10.4 Container-managed eager singleton

```dart
getIt.registerSingleton<Box<CachedSources>>(sourcesBox);
```

Used when the object cannot be built lazily — here because `openBox` is async.

### 10.5 So which do I use?

Prefer 10.3. Keep 10.1 when it is genuinely self-contained and nobody needs to
replace it — `DioClient` is exactly that, and it is left in place as a
deliberate contrast, wrapped by the container:

```dart
getIt.registerLazySingleton<Dio>(() => DioClient.instance);
```

That line is worth staring at: get_it does not *forbid* a hand-rolled
singleton. It gives call sites a type to ask for instead of a class name to
reach into.

Avoid 10.2 entirely. If you find yourself writing a mutable public static so
tests can swap it, that is the moment to reach for a container.

**Stretch exercise:** make `DioClient._getDio()` public as `DioClient.buildDio()`
and register `getIt.registerLazySingleton<Dio>(DioClient.buildDio)`, deleting
the static field. Then the container is the only singleton mechanism left in
the app.

---

## 11. `lib/main.dart` — the order matters

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  Hive.registerAdapters();

  await setupServiceLocator();

  runApp(const MyApp());
}
```

Four steps, and none of them can move:

1. **`WidgetsFlutterBinding.ensureInitialized()`** — `initFlutter` reaches for
   `path_provider`, which is a plugin, and plugins need the binding. Skip this
   and you get *"Binding has not yet been initialized"*.
2. **`Hive.initFlutter('news_app_c19')`** — decides where the database files
   live. On Android that is inside the app's own documents directory; on web it
   is IndexedDB and the path is ignored. The argument is a subfolder name, and
   it is not decoration: on Windows and macOS the "documents directory" is the
   *user's* Documents folder, so calling `initFlutter()` with no argument drops
   `sources_cache.hive` and `articles_cache.hive` straight into it. Always pass
   a subfolder.
3. **`Hive.registerAdapters()`** — teaches Hive about our four types. Must come
   before any `openBox` of a typed box; the box cannot decode what Hive cannot
   parse.
4. **`setupServiceLocator()`** — opens the boxes and builds the graph.

Note the split: `main` handles the *platform* questions (bindings, where files
go), `setupServiceLocator` handles the *graph* questions (what depends on
what). That is why the service locator file has no `initFlutter` call in it and
stays usable from a test.

`main` is now `Future<void> main() async` because of the awaits. That is normal
and required.

### If the app shows a black screen on launch

An exception thrown inside `setupServiceLocator()` happens **before**
`runApp`, so there is no widget tree to show an error in — you get a black
screen and a stack trace in the console. The usual cause is a schema mismatch
after editing a model (see §4.4). The student escape hatch is to uninstall the
app, which deletes the boxes.

---

## 12. What to demo live

Do this on Windows, Android, or iOS. **Not Chrome** — the browser has its own
caching and IndexedDB behaviour, which muddies the demo.

1. **Online, open a category.** PrettyDioLogger prints the
   `top-headlines/sources` request. Tabs appear.
2. **Hot restart and open the same category.** *No network request in the
   console*, and the tabs appear anyway. That is branch 1 of the policy table —
   the cache is under an hour old, so the app never asked.
3. **Kill the app, turn on airplane mode, reopen, same category.** Everything
   still renders. That is branch 3, and it is the demo this whole session
   exists for. It works no matter how long ago you fetched — try it again
   tomorrow — because eviction is on the 7-day retention horizon, not the
   1-hour freshness TTL (§6.5).
4. **Airplane mode, open a category you have never opened.** The error screen
   with a working "Try again". Branch 4 — there is genuinely nothing to show.
5. **Change `kApproach` in `lib/ui/screens/home_screen.dart`** to `cubit`, then
   `cubitSealed`, and repeat steps 2–4. Behaviour is identical every time,
   because none of those files know a cache exists. This is the punchline for
   the repository-pattern topic.
6. **Optional:** open the Hive CE Inspector in Flutter DevTools and look inside
   `sources_cache` and `articles_cache`.

---

## 13. Files changed in this session

**New:**

| File | What it is |
|---|---|
| `lib/data/local/cache_models.dart` | `CachedSources` / `CachedArticles` — payload + timestamp |
| `lib/data/local/news_local_data_source.dart` | the cache contract and its Hive implementation |
| `lib/hive/hive_adapters.dart` | the `@GenerateAdapters` list |
| `lib/hive/hive_adapters.g.dart` | generated adapters (committed) |
| `lib/hive/hive_registrar.g.dart` | generated `Hive.registerAdapters()` (committed) |
| `lib/hive/hive_adapters.g.yaml` | generated schema — **must** be committed |
| `lib/core/di/service_locator.dart` | `getIt` and `setupServiceLocator()` |
| `test/data/local/news_local_data_source_test.dart` | 11 tests, real Hive on a temp dir |
| `test/data/repositories/news_repository_test.dart` | 12 tests, caching policy, no Hive |

**Changed:**

| File | Change |
|---|---|
| `pubspec.yaml` | +hive_ce, hive_ce_flutter, get_it, hive_ce_generator, build_runner |
| `lib/main.dart` | async main: bindings → Hive → adapters → service locator |
| `lib/data/repositories/news_repository.dart` | takes a local data source; caching policy; `static instance` deleted |
| the 6 state holders | one line each: `NewsRepository.instance` → `getIt<NewsRepository>()` |
| the 3 widget tests | static swap → `getIt.reset()` + `registerSingleton` |
| `.gitignore` | stopped ignoring `docs/` |

**Unchanged, and worth noticing:** every model, every widget, and the six state
holder *unit* tests. A change to where data comes from should not reach the UI,
and it did not.

---

## 14. Exercises

1. **Break the nested adapter.** Remove `AdapterSpec<Source>()` from
   `hive_adapters.dart`, regenerate, run the tests. Read the failure. Put it
   back.
2. **Rename a field.** Rename `Source.name` to `Source.title`, regenerate, and
   watch cached data come back null. Then fix it properly by editing the key in
   `hive_adapters.g.yaml` before regenerating.
3. **Switch to network-first.** Delete the fresh-cache branch from
   `NewsRepositoryImpl.getSources`. Which tests fail? Are they the ones you
   expected?
4. **Change the TTL to 10 seconds** and re-run demo step 2.
5. **Add `forceRefresh`.** Add a `bool forceRefresh = false` parameter to
   `NewsRepository.getSources` and wire it to a pull-to-refresh. Notice how
   many fake repositories in `test/` have to change — that is the real cost of
   changing an interface, and a good argument for getting it right early.
6. **Finish the singleton cleanup.** Do the stretch exercise in §10.5 and make
   the container the only singleton mechanism in the app.
