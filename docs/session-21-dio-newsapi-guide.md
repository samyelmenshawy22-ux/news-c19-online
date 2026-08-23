# Session 21 — Dio + NewsAPI Integration: Line-by-Line Guide

This document walks through everything added on the `feature/newsapi-dio-integration`
branch: what each concept means, why it's used, and what every line of every
changed file does. Read this alongside the code, not instead of it.

Companion doc: `docs/dio-reference.md` covers Dio itself in depth (every class,
every parameter). This doc is about *how we used it* in this app.

---

## 1. The big picture

Before this branch, the app was a static UI: `CategoryModel.categories` was a
hardcoded list, the category-details screen showed 8 fake "CNN" tabs, and every
news card showed the same hardcoded title/author/image.

This branch replaces the fake data with real calls to
[newsapi.org](https://newsapi.org/docs), using **Dio** as the HTTP client. The
data flow is now:

```
tap a category
  -> GET /v2/top-headlines/sources?category=<id>      (real sources for that category)
  -> build one tab per source
  -> per tab: GET /v2/top-headlines?sources=<sourceId>  (real articles for that source)
  -> render each article in a NewsItem card
```

Three new concepts were introduced, one file each is the "answer" to each topic:

| Topic | File |
|---|---|
| Dio HTTP client setup | `lib/core/network/dio_client.dart` |
| Dio interceptors for API key injection | `lib/core/network/api_key_interceptor.dart` |
| PrettyDioLogger | also `lib/core/network/dio_client.dart` (it's registered there) |

Everything else (models, service, UI changes) is plumbing to make those three
things demonstrable against a real screen instead of a REPL.

---

## 2. `pubspec.yaml`

```yaml
dependencies:
  dio: ^5.7.0
  pretty_dio_logger: ^1.4.0
```

- **`dio`** — the HTTP client package. Replaces what you'd otherwise do with
  Dart's built-in `http` package or raw `HttpClient`. Dio gives you interceptors,
  automatic JSON decoding, timeouts, cancellation, and much better error objects
  out of the box.
- **`pretty_dio_logger`** — a third-party Dio interceptor that pretty-prints
  every request/response to the console. Purely a developer-experience tool —
  it doesn't affect what the app does, only what you see while it runs.

After adding these, `flutter pub get` downloads them and updates `pubspec.lock`
(the lockfile pins exact resolved versions so builds are reproducible).

---

## 3. `lib/core/network/api_constants.dart`

```dart
class ApiConstants {
  ApiConstants._();

  static const String baseUrl = "https://newsapi.org/v2/";

  // Replace with your own key from https://newsapi.org/account before running.
  // Never commit a real key here.
  static const String apiKey = "YOUR_NEWSAPI_KEY_HERE";

  static const String topHeadlinesSources = "top-headlines/sources";
  static const String topHeadlines = "top-headlines";
}
```

Line by line:

- `class ApiConstants {` — a plain class used purely as a namespace for
  constants. No instance data.
- `ApiConstants._();` — a **private named constructor** (the leading
  underscore makes it private to this file/library). Because it's the *only*
  constructor and it's private, `ApiConstants()` can never be called from
  outside this file. This is the standard Dart idiom for "this class is never
  meant to be instantiated, it's just a bag of statics."
- `static const String baseUrl = ...` — `static` means it belongs to the class,
  not an instance (`ApiConstants.baseUrl`, no object needed). `const` means it's
  a compile-time constant — baked into the app binary, not computed at runtime.
  This is NewsAPI's versioned base URL; every endpoint path is relative to it.
- `apiKey` — the credential NewsAPI uses to authenticate every request. It is
  **intentionally left as a placeholder string** in every commit. Real keys
  must never be committed to git — anyone with the repo (or its history) could
  read a real key and use your quota. Each developer/student pastes their own
  key here *locally* and never stages that change.
- `topHeadlinesSources` / `topHeadlines` — the two endpoint paths this app
  calls, kept as named constants instead of magic strings scattered through
  the service file. If NewsAPI ever changes a path, there's exactly one place
  to update it.

---

## 4. `lib/core/network/api_key_interceptor.dart`

```dart
import 'package:dio/dio.dart';
import 'package:news_app_c19/core/network/api_constants.dart';

class ApiKeyInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['X-Api-Key'] = ApiConstants.apiKey;
    handler.next(options);
  }
}
```

This is the concrete answer to "Dio interceptors for API key injection."

- `class ApiKeyInterceptor extends Interceptor` — `Interceptor` is a class Dio
  provides with three overridable hook methods: `onRequest`, `onResponse`, and
  `onError`. Every request/response that flows through a `Dio` instance passes
  through every interceptor registered on it, in order. This is Dio's version
  of Express/OkHttp middleware.
- `onRequest(RequestOptions options, RequestInterceptorHandler handler)` — this
  hook fires **before** the request is actually sent over the network.
  `options` is the mutable request being built (method, path, headers, query
  params, body, etc). `handler` is how you tell Dio what to do next.
- `options.headers['X-Api-Key'] = ApiConstants.apiKey;` — mutates the outgoing
  request to add an HTTP header. NewsAPI accepts the key either as a header
  (`X-Api-Key`) or a query parameter (`apiKey=...`); the header is used here so
  the key doesn't end up baked into every logged/cached URL.
- `handler.next(options);` — tells Dio "continue processing this request with
  the (possibly modified) options." This is important: if you forget to call
  `handler.next(options)` (or `.resolve(...)`/`.reject(...)`), **the request
  hangs forever** — nothing tells Dio to proceed.

The payoff: because this interceptor is registered once on the shared `Dio`
instance (see next section), **every single API call in the app automatically
gets the key attached** — `NewsApiService` never has to think about auth. This
is the whole point of interceptors: pull cross-cutting concerns (auth, logging,
retry, refresh tokens) out of individual call sites.

---

## 5. `lib/core/network/dio_client.dart`

```dart
import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:news_app_c19/core/network/api_constants.dart';
import 'package:news_app_c19/core/network/api_key_interceptor.dart';

class DioClient {
  static Dio? _dio;

  static Dio get instance {
    _dio ??= _build();
    return _dio!;
  }

  static Dio _build() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );

    dio.interceptors.addAll([
      ApiKeyInterceptor(),
      PrettyDioLogger(
        requestHeader: true,
        requestBody: true,
        responseBody: true,
        compact: true,
      ),
    ]);

    return dio;
  }
}
```

This is the answer to "Dio HTTP client setup" — and it's where the logger gets
wired in too.

- `static Dio? _dio;` — a private, nullable, static field. Starts as `null`.
  This is where the single shared `Dio` instance will be cached once built.
- `static Dio get instance { _dio ??= _build(); return _dio!; }` — a **lazy
  singleton** getter. `??=` means "assign only if currently null." The first
  time anything reads `DioClient.instance`, `_build()` runs and the result is
  cached; every call after that returns the same cached `Dio` object instantly.
  `_dio!` asserts non-null (safe here — the line above guarantees it).

  Why a singleton at all? A `Dio` instance is meant to be reused — creating a
  new one per request would mean re-registering interceptors and losing any
  connection pooling Dio/the underlying HTTP client does. One shared client for
  the whole app is the standard pattern.

- `Dio(BaseOptions(...))` — constructs the client. `BaseOptions` holds settings
  that apply to *every* request made with this instance, so individual calls
  don't have to repeat them:
  - `baseUrl` — prepended to every relative path you pass to `.get()`, `.post()`,
    etc. Because of this, `NewsApiService` just says `_dio.get('top-headlines')`
    instead of the full URL.
  - `connectTimeout` — how long Dio waits to establish the TCP connection
    before giving up and throwing a `DioException`.
  - `receiveTimeout` — how long Dio waits for the response body to finish
    arriving once the connection is made. Both are set to 15 seconds here —
    generous enough for a mobile network demo, not so long that a dead network
    hangs the UI indefinitely.

- `dio.interceptors.addAll([...])` — `dio.interceptors` is a `List<Interceptor>`
  (technically an `Interceptors` collection, but you can treat it like a list).
  **Order matters**: interceptors run `onRequest` in the order they were added,
  and `onResponse`/`onError` in *reverse* order (like nested middleware/an
  onion). Here:
  1. `ApiKeyInterceptor()` runs first on the way out — it injects the header.
  2. `PrettyDioLogger(...)` runs second — so by the time it logs the request,
     the `X-Api-Key` header is already present and gets printed too (worth
     flagging live in class: don't screen-share this console with a real key
     in it).

  `PrettyDioLogger` parameters used here:
  - `requestHeader: true` — print outgoing headers (including the injected key).
  - `requestBody: true` — print the outgoing request body (empty for our GETs,
    but relevant the moment you add a POST).
  - `responseBody: true` — print the JSON response body, so you can see the
    real NewsAPI payload shape in the console without a separate tool like
    Postman.
  - `compact: true` — a denser single-block console format instead of Dio's
    default verbose multi-line dump. See `docs/dio-reference.md` for the full
    parameter list this package supports.

---

## 6. `lib/models/source_model.dart`

```dart
class SourceModel {
  final String id;
  final String name;

  SourceModel({required this.id, required this.name});

  factory SourceModel.fromJson(Map<String, dynamic> json) {
    return SourceModel(
      id: json['id'] as String,
      name: json['name'] as String,
    );
  }
}
```

- `final String id; final String name;` — immutable fields. NewsAPI's
  `/top-headlines/sources` response includes more fields (`description`,
  `url`, `category`, `language`, `country`) but this app only needs `id` (used
  to query articles) and `name` (used as the tab label), so only those two are
  modeled. Don't model fields you don't use.
- `SourceModel({required this.id, required this.name});` — a constructor using
  Dart's shorthand `this.field` parameters, both marked `required` since
  there's no sensible default for either.
- `factory SourceModel.fromJson(Map<String, dynamic> json)` — a **factory
  constructor**: unlike a normal constructor, a factory can contain logic and
  doesn't have to return a new instance every time (it always does here, but
  the mechanism allows for caching, returning a subtype, etc). This is the
  standard Dart pattern for "build me from a decoded JSON map."
- `json['id'] as String` — NewsAPI's JSON is decoded by Dio into a
  `Map<String, dynamic>` automatically (see §8). Indexing it returns `dynamic`,
  so `as String` casts it to the type we expect. If the field were missing or
  the wrong type, this throws — deliberately, since a source without an `id`
  is a bug worth surfacing loudly rather than silently rendering an empty tab.

---

## 7. `lib/models/article_model.dart`

```dart
class ArticleModel {
  final String sourceName;
  final String? author;
  final String title;
  final String? description;
  final String url;
  final String? urlToImage;
  final String publishedAt;

  ArticleModel({
    required this.sourceName,
    required this.author,
    required this.title,
    required this.description,
    required this.url,
    required this.urlToImage,
    required this.publishedAt,
  });

  factory ArticleModel.fromJson(Map<String, dynamic> json) {
    return ArticleModel(
      sourceName: (json['source']?['name'] as String?) ?? '',
      author: json['author'] as String?,
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      url: (json['url'] as String?) ?? '',
      urlToImage: json['urlToImage'] as String?,
      publishedAt: (json['publishedAt'] as String?) ?? '',
    );
  }
}
```

Same pattern as `SourceModel`, with one important difference: **nullability**.

- `String? author`, `String? description`, `String? urlToImage` — NewsAPI
  regularly returns `null` for these fields (wire agencies often omit author;
  many articles have no image). Modeling them as nullable (`String?`) instead
  of forcing a non-null default *in the model* keeps the model honest about
  what the API actually sends — the UI layer decides how to fall back (see §10).
- `sourceName`, `title`, `url`, `publishedAt` are modeled as non-nullable
  `String`, but notice the parsing still defends against `null`:
  `(json['title'] as String?) ?? ''`. This reads as: cast to a nullable
  `String?` first (safe even if the key is missing/null), then `?? ''` falls
  back to an empty string. This is different from `json['title'] as String`,
  which would **throw** if `title` were ever null. The four "should basically
  always be present" fields get a safe empty-string fallback instead of a
  crash; the three fields NewsAPI is known to omit are left genuinely nullable
  so the UI can show a *deliberate* fallback (like "By: `<source name>`")
  rather than an empty string.
- `json['source']?['name'] as String?` — `source` is itself a nested object
  (`{"id": ..., "name": ...}`) in the API response, not a flat field. The `?.`
  (null-aware access) means "if `json['source']` is null, don't even try to
  index `['name']` — just produce `null`" instead of throwing.

---

## 8. `lib/network/news_api_service.dart`

```dart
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
```

This is the only file in the app that calls Dio's `.get()` directly — every
screen goes through it rather than touching `Dio` itself. That's a deliberate
boundary: UI code shouldn't know about HTTP, query params, or JSON shapes.

- `final Dio _dio; NewsApiService(this._dio);` — the service receives its
  `Dio` instance via **constructor injection** rather than reaching for
  `DioClient.instance` internally. This is what makes it possible to swap in a
  fake/mock `Dio` in a test without touching this class.
- `Future<List<SourceModel>> getSources({required String category}) async` —
  returns a `Future` because network calls are asynchronous; `async` lets the
  method body use `await` instead of chaining `.then()`.
- `await _dio.get(path, queryParameters: {...})` — issues an HTTP GET to
  `baseUrl + path` (`baseUrl` came from `BaseOptions` in §5, so this resolves
  to `https://newsapi.org/v2/top-headlines/sources`). `queryParameters` is a
  `Map<String, dynamic>` that Dio automatically URL-encodes and appends as
  `?category=business` etc — no manual string concatenation.
- `response.data` — Dio's `Response.data` is already the **decoded** body.
  Because the response content-type is `application/json`, Dio's default
  transformer has already parsed it into a `Map<String, dynamic>` (or `List`,
  or primitive) for you — no manual `jsonDecode` needed anywhere in this app.
- `response.data['sources'] as List` — NewsAPI wraps the array under a
  `sources` key (full shape: `{"status": "ok", "sources": [...]}`). Cast to a
  raw `List` first because its element type is `dynamic` until each element is
  parsed.
- `.map((json) => SourceModel.fromJson(json as Map<String, dynamic>)).toList()`
  — converts each raw JSON object in the list into a typed `SourceModel`.
  `.map` is lazy, so `.toList()` forces evaluation and gives back a concrete
  `List<SourceModel>`.
- `getTopHeadlines` follows the identical shape, just against a different
  endpoint/query param (`sources=<id>` instead of `category=<id>`) and a
  different response key (`articles` instead of `sources`).

**Why `sources=` instead of `country=`+`category=` for the article list:**
`top-headlines?country=us&category=X` can legitimately return `200 OK` with an
empty `articles` array for some category/key combinations — a silent blank
screen with no error, bad for a live demo. Querying by the specific `sources`
id returned from the sources endpoint avoids that failure mode entirely, and
it's also what makes the tabs *mean* something (each tab is a specific
publication, not a generic country/category bucket).

---

## 9. `lib/ui/categories_details/categories_details_content.dart`

Previously a `StatelessWidget` with a hardcoded `List<String> sources = ["CNN",
"CNN", ...]`. Now:

```dart
class CategoriesDetailsContent extends StatefulWidget {
  final CategoryModel category;
  const CategoriesDetailsContent({super.key, required this.category});
  @override
  State<CategoriesDetailsContent> createState() => _CategoriesDetailsContentState();
}
```

- Converted from `StatelessWidget` to `StatefulWidget` because it now needs to
  **hold onto a `Future`** across rebuilds (see below) — stateless widgets
  rebuild their `build()` fresh every time with no memory between calls, which
  would mean re-firing the network request on every rebuild if the fetch
  logic lived in `build()`.
- `final CategoryModel category;` — the widget now takes the tapped category
  as a required constructor parameter instead of assuming what to show.

```dart
class _CategoriesDetailsContentState extends State<CategoriesDetailsContent> {
  final NewsApiService _newsApiService = NewsApiService(DioClient.instance);
  late Future<List<SourceModel>> _sourcesFuture;

  @override
  void initState() {
    super.initState();
    _sourcesFuture = _newsApiService.getSources(category: widget.category.id);
  }
```

- `NewsApiService(DioClient.instance)` — this is where the shared singleton
  `Dio` from §5 actually gets handed to the service.
- `late Future<List<SourceModel>> _sourcesFuture;` — `late` because it isn't
  given a value at declaration time; it's assigned in `initState`. Declaring
  it as a field (not a local variable inside `build`) is what prevents
  re-fetching on every rebuild — `initState` runs exactly once per widget
  instance's lifetime.
- `initState()` — a `State` lifecycle method that runs once, right after the
  widget is inserted into the tree, before the first `build()`. Firing the
  network call here (not in `build()`) is the standard Flutter pattern for
  "fetch once when this screen appears."

```dart
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<SourceModel>>(
      future: _sourcesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          return Scaffold(body: Center(child: Text('Failed to load sources: ${snapshot.error}')));
        }
        final sources = snapshot.data ?? [];
        if (sources.isEmpty) {
          return const Scaffold(body: Center(child: Text('No sources found for this category')));
        }
        return DefaultTabController(
          length: sources.length,
          child: Scaffold(
            appBar: AppBar(
              bottom: TabBar(
                tabs: sources.map((source) => Tab(text: source.name)).toList(),
              ),
            ),
            body: TabBarView(
              children: [
                ...sources.map((source) => NewsListview(
                  newsApiService: _newsApiService,
                  sourceId: source.id,
                )),
              ],
            ),
          ),
        );
      },
    );
  }
}
```

- `FutureBuilder<List<SourceModel>>` — a Flutter widget that rebuilds itself
  based on the state of a `Future`: pending, error, or done-with-data. It's
  the standard glue between an async data source and synchronous widget
  rebuilding, without hand-rolling `setState` calls yourself.
- `snapshot.connectionState == ConnectionState.waiting` — true while the
  future hasn't completed yet → show a spinner.
- `snapshot.hasError` — true if the future completed by *throwing* (e.g. a
  `DioException` from a timeout, a 401 from a bad key, a cast failure from
  unexpected JSON). `snapshot.error` holds the thrown object, interpolated
  straight into the error text for now (fine for a classroom demo; a
  production app would map specific exception types to friendlier copy).
- `snapshot.data ?? []` — once complete-without-error, `snapshot.data` holds
  the `List<SourceModel>` the future resolved to. The `?? []` is defensive
  (the type system allows `data` to be null even in a completed state).
- Empty-list check — handles the "200 OK but genuinely nothing found"
  case distinctly from both loading and error, so it's never silently
  confused with either.
- `DefaultTabController(length: sources.length, ...)` — same widget as the
  original static version, just driven by the real, variable-length list of
  sources instead of a hardcoded `8`.
- `sources.map((source) => Tab(text: source.name)).toList()` — one tab per
  real source name (e.g. "BBC News", "CNN", "Reuters" — whatever NewsAPI
  actually has for that category), replacing the old `sources.map((source) =>
  Tab(text: source))` over the fake repeated-"CNN" list.
- `NewsListview(newsApiService: _newsApiService, sourceId: source.id)` — one
  list view per tab, each told which specific source to fetch articles for.
  Passing `_newsApiService` down (rather than each `NewsListview` building its
  own) means every tab shares the same service/Dio instance — one client, one
  set of interceptors, for the whole screen.

---

## 10. `lib/ui/categories_details/news_listView.dart`

Previously `StatelessWidget` that just repeated a hardcoded `NewsItem()`
`sources.length` times, ignoring the actual source per tab (a bug in the
original mock — every tab showed identical fake data). Now:

```dart
class NewsListview extends StatefulWidget {
  final NewsApiService newsApiService;
  final String sourceId;
  const NewsListview({super.key, required this.newsApiService, required this.sourceId});
  @override
  State<NewsListview> createState() => _NewsListviewState();
}

class _NewsListviewState extends State<NewsListview> {
  late Future<List<ArticleModel>> _articlesFuture;

  @override
  void initState() {
    super.initState();
    _articlesFuture = widget.newsApiService.getTopHeadlines(sourceId: widget.sourceId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ArticleModel>>(
      future: _articlesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Failed to load articles: ${snapshot.error}'));
        }
        final articles = snapshot.data ?? [];
        if (articles.isEmpty) {
          return const Center(child: Text('No articles found'));
        }
        return ListView.separated(
          padding: EdgeInsets.symmetric(vertical: 20),
          itemBuilder: (context, index) => NewsItem(article: articles[index]),
          separatorBuilder: (context, index) => SizedBox(height: 16),
          itemCount: articles.length,
        );
      },
    );
  }
}
```

This mirrors §9's pattern exactly, one screen-level down:

- Same `StatelessWidget` → `StatefulWidget` conversion, same reasoning
  (need `initState` to fetch exactly once per tab, not on every rebuild —
  each `TabBarView` child is itself only built once and kept alive by
  `DefaultTabController`, so this also avoids re-fetching every time you
  swipe back to a tab you've already visited).
- `widget.newsApiService.getTopHeadlines(sourceId: widget.sourceId)` — each
  tab fetches articles scoped to *its own* source, fixing the original bug
  where every tab showed the same list.
- Same `FutureBuilder` waiting/error/empty/data states as §9, at list-item
  granularity instead of tab-bar granularity — so if one source's articles
  fail to load, only that tab shows an error; the others are unaffected.
- `ListView.separated(itemBuilder: ..., separatorBuilder: ..., itemCount:
  articles.length)` — unchanged shape from the original, just now driven by
  `articles.length` (real, variable) instead of `sources.length` (always the
  same fake `8`), and `NewsItem(article: articles[index])` now passes real
  data into each card instead of building a parameterless dummy widget.

---

## 11. `lib/ui/categories_details/news_item.dart`

Previously hardcoded a fixed title, fixed author, fixed "15 minutes ago", and
always loaded the same local asset image. Now takes a real `ArticleModel`:

```dart
class NewsItem extends StatelessWidget {
  final ArticleModel article;
  const NewsItem({super.key, required this.article});
```

- Stayed `StatelessWidget` — this widget has no state of its own, it purely
  renders whatever `ArticleModel` it's handed. All the async work happens one
  level up in `NewsListview`.

```dart
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: article.urlToImage == null
                ? Image.asset("assets/images/news_img.png", fit: BoxFit.cover, height: imageHeight)
                : Image.network(
                    article.urlToImage!,
                    fit: BoxFit.cover,
                    height: imageHeight,
                    errorBuilder: (context, error, stackTrace) =>
                        Image.asset("assets/images/news_img.png", fit: BoxFit.cover, height: imageHeight),
                  ),
          ),
```

- `article.urlToImage == null` — recall from §7 that `urlToImage` is
  genuinely nullable in the model because NewsAPI omits it often. When it's
  null, there's no URL to even attempt loading, so this branch goes straight
  to the local placeholder asset (`assets/images/news_img.png`, the same
  image the original static mock always used).
- `Image.network(article.urlToImage!, ...)` — when a URL *is* present, load it
  from the network. `!` is safe here specifically because this branch is
  guarded by the `== null` check above — the type system can't infer that on
  its own inside a ternary, so the `!` documents "we just proved this isn't
  null."
- `errorBuilder: (context, error, stackTrace) => Image.asset(...)` — handles
  the *other* failure mode: the URL is non-null but the image fails to load
  (dead link, network hiccup, 404). Without this, a broken image URL would
  show Flutter's default red-X broken-image icon. This is a second, distinct
  fallback path from the null-check above, both landing on the same
  placeholder asset.

```dart
          Text(article.title, style: Theme.of(context).textTheme.labelLarge),
          Row(
            children: [
              Text("By : ${article.author ?? article.sourceName}", style: ...),
              Spacer(),
              Text(article.publishedAt.split('T').first, style: ...),
            ],
          ),
```

- `article.title` — real headline instead of the hardcoded canyoneering
  story.
- `article.author ?? article.sourceName` — when `author` is null (common),
  fall back to showing the source's name instead (e.g. "By : Reuters") rather
  than an empty "By : " label. This is the UI-level fallback decision that
  §7 deliberately left to this layer instead of baking a default into the
  model.
- `article.publishedAt.split('T').first` — `publishedAt` from NewsAPI is an
  ISO-8601 timestamp string, e.g. `"2026-08-11T14:32:00Z"`. `.split('T')`
  breaks it into `["2026-08-11", "14:32:00Z"]`; `.first` takes just the date
  part. This is a deliberately minimal substitute for the original's
  hardcoded relative time ("15 minutes ago") — doing real relative-time
  formatting well (a proper "3 hours ago") needs a package like `timeago`,
  which is out of scope for this Dio-focused lesson. Worth calling out to
  students as a "you could extend this" point rather than a finished feature.

---

## 12. `lib/ui/screens/home_screen.dart`

Only one line changed:

```dart
body: selectedCategory == null
    ? CategoriesContent(onCategoryClicked: onCategoryClicked)
    : CategoriesDetailsContent(category: selectedCategory!),
```

Previously `CategoriesDetailsContent()` was called with no arguments. The
category-tap wiring (`onCategoryClicked`, `setState(() => selectedCategory =
category)`) already existed before this branch — it's a straightforward
conditional body swap, not `Navigator.push`. The only gap was that
`CategoriesDetailsContent` didn't yet know *which* category was tapped; now
that it requires a `category` parameter (§9), `selectedCategory!` (non-null
because this branch of the ternary only runs when it isn't null) is passed
through.

---

## 13. What to demo live

1. Open the console, tap a category, and point out the `PrettyDioLogger`
   output: the request URL, the injected `X-Api-Key` header, and the raw JSON
   response — this ties §4 (interceptor) and §5 (logger) directly to visible
   output.
2. Temporarily break the key in `api_constants.dart` (`"bad-key"`) and show
   the resulting `401` surfacing through `snapshot.hasError` in the UI —
   demonstrates the interceptor → Dio → `DioException` → `FutureBuilder` chain
   end to end.
3. Pick a category/source combo known to have articles with a null `author`
   or `urlToImage` and show the fallback UI *not* crashing — ties back to the
   nullable-field modeling decision in §7.
