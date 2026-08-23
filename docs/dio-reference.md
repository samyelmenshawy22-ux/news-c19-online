# Dio Reference — Every Concept, Every Parameter

A standalone reference for the [`dio`](https://pub.dev/packages/dio) package
(and `pretty_dio_logger`, its companion used in this project). Written for
teaching: it explains *what exists and why*, not just this app's usage of it.
For how this app specifically uses Dio, see
`docs/session-21-dio-newsapi-guide.md`.

Version referenced: `dio: ^5.7.0`.

---

## 1. Why Dio instead of `package:http`?

Dart's built-in-ish `http` package is minimal: you get `get`/`post`/etc and a
`Response` with a string body. Dio adds, out of the box:

- **Interceptors** — hook into every request/response/error (auth, logging,
  retry, token refresh) without touching call sites.
- **Automatic JSON decoding** — `response.data` is already a `Map`/`List`, not
  a raw string you have to `jsonDecode` yourself.
- **Timeouts** built into configuration (`http` requires wrapping calls in
  `.timeout()` manually).
- **Rich error type** (`DioException`) that distinguishes timeout vs. bad
  response vs. cancellation vs. connection error, instead of a generic
  exception.
- **Request cancellation** via `CancelToken`.
- **FormData / file upload** support (multipart requests) built in.
- **Global + per-request configuration** — set something once on the client,
  override it for a single call when needed.

The tradeoff: it's a third-party dependency (not part of core Dart/Flutter),
and its surface area is bigger — which is exactly why it's worth a dedicated
reference.

---

## 2. The `Dio` class

```dart
final dio = Dio(); // uses default BaseOptions
final dio = Dio(BaseOptions(...)); // customized
```

`Dio` is the client object. You typically create **one instance per
distinct backend/base URL** and reuse it everywhere (see §3 on why).

### Core request methods

All return `Future<Response<T>>` and share a common shape: a path (resolved
against `baseUrl` if relative), optional query parameters, optional body data,
optional per-request `Options`.

| Method | Typical use |
|---|---|
| `dio.get(path, {queryParameters, options, cancelToken, onReceiveProgress})` | Read data, no body |
| `dio.post(path, {data, queryParameters, options, cancelToken, onSendProgress, onReceiveProgress})` | Create, has a body |
| `dio.put(path, {data, queryParameters, options, ...})` | Full update, has a body |
| `dio.patch(path, {data, queryParameters, options, ...})` | Partial update, has a body |
| `dio.delete(path, {data, queryParameters, options, ...})` | Delete, body usually omitted |
| `dio.head(path, {...})` | Headers only, no body |
| `dio.request(path, {data, queryParameters, options: Options(method: 'CUSTOM')})` | Escape hatch for anything not above |
| `dio.download(urlPath, savePath, {onReceiveProgress, ...})` | Stream a response straight to a file |
| `dio.fetch(RequestOptions)` | Lowest-level — most other methods build a `RequestOptions` and call this |

Every one of these ultimately flows through the interceptor chain (§6) before
the request leaves the device, and again on the way back for the response.

### Common parameters across request methods

- **`data`** — the request body. Can be a `Map` (Dio JSON-encodes it by
  default), a `String`, a `List<int>` (raw bytes), a `Stream<List<int>>`, or a
  `FormData` (§8).
- **`queryParameters`** — a `Map<String, dynamic>` appended to the URL as
  `?key=value&key2=value2`. Dio URL-encodes values automatically. `null`
  values are typically omitted; `List` values get repeated (`?tag=a&tag=b`)
  depending on `ListFormat` settings.
- **`options`** — a per-request `Options` object (§5) to override headers,
  content-type, response type, etc *for this one call* without touching
  `BaseOptions`.
- **`cancelToken`** — a `CancelToken` (§9) that lets you cancel this specific
  in-flight request from elsewhere in your code.
- **`onSendProgress` / `onReceiveProgress`** — `void Function(int count, int
  total)` callbacks for upload/download progress bars.

---

## 3. `BaseOptions` — client-wide configuration

Passed once, to `Dio(BaseOptions(...))`, and applied to every request made
with that instance (unless overridden per-call via `Options`).

```dart
BaseOptions(
  baseUrl: 'https://newsapi.org/v2/',
  connectTimeout: Duration(seconds: 15),
  receiveTimeout: Duration(seconds: 15),
  sendTimeout: Duration(seconds: 15),
  headers: {'Accept': 'application/json'},
  queryParameters: {}, // merged into every request's query params
  contentType: 'application/json',
  responseType: ResponseType.json,
  validateStatus: (status) => status != null && status < 500,
  followRedirects: true,
  maxRedirects: 5,
  receiveDataWhenStatusError: true,
  extra: {}, // arbitrary bag of custom data, readable in interceptors
  listFormat: ListFormat.multi,
)
```

Field by field:

- **`baseUrl`** — prefix prepended to every relative request path. The
  single biggest reason to configure a shared client instead of calling raw
  HTTP methods everywhere: every call site becomes just the path.
- **`connectTimeout`** — max time to establish the connection. Throws a
  `DioException` with `type: DioExceptionType.connectionTimeout` if exceeded.
- **`receiveTimeout`** — max time to receive the response body after the
  connection is made. `DioExceptionType.receiveTimeout` on exceed.
- **`sendTimeout`** — max time to *send* the request body (relevant for large
  uploads). `DioExceptionType.sendTimeout` on exceed.
- **`headers`** — a `Map<String, dynamic>` merged into every request's
  headers. Good home for things like `Accept: application/json` that never
  change; per-request or auth-token headers usually belong in an interceptor
  instead (they change at runtime).
- **`queryParameters`** — merged into every request's query string. Rarely
  used at the `BaseOptions` level (an API-key-as-query-param setup is one
  legitimate use, though a header via interceptor is usually cleaner — see the
  companion guide).
- **`contentType`** — default `Content-Type` header for request bodies.
- **`responseType`** — how to interpret the raw response bytes:
  - `ResponseType.json` (default) — decode as JSON into `Map`/`List`/primitive.
  - `ResponseType.plain` — keep as a `String`.
  - `ResponseType.bytes` — keep as raw `Uint8List` (e.g. downloading a file).
  - `ResponseType.stream` — expose as a `ResponseBody` stream (e.g. large
    downloads you want to pipe somewhere without buffering in memory).
- **`validateStatus`** — a `bool Function(int? status)` deciding which HTTP
  status codes are treated as "success" (won't throw). Default rejects `>=
  400`. Override this if you want to handle 4xx responses via `response.data`
  instead of catching a `DioException` — a legitimate style choice, though
  the interceptor/exception path is more idiomatic for genuine errors.
- **`followRedirects`** / **`maxRedirects`** — whether/how many HTTP redirects
  to follow automatically.
- **`receiveDataWhenStatusError`** — whether to still parse/attach a response
  body even when `validateStatus` rejects the status code (useful — error
  responses often have a useful JSON body, e.g. `{"message": "invalid key"}`).
- **`extra`** — a free-form `Map<String, dynamic>` you can stash anything in
  at request-creation time and read back inside an interceptor (e.g. "skip
  auth for this call," "this call shouldn't be logged").
- **`listFormat`** — how a `List` value in `queryParameters` gets serialized:
  `multi` (`?a=1&a=2`), `multiCompatible`, `csv` (`?a=1,2`), `ssv`, `tsv`,
  `pipes`.

---

## 4. `Options` — per-request overrides

Same shape as many `BaseOptions` fields, but scoped to a single call:

```dart
dio.get(
  'endpoint',
  options: Options(
    headers: {'X-Custom': 'value'},
    responseType: ResponseType.plain,
    contentType: 'application/x-www-form-urlencoded',
    method: 'GET', // used mainly with dio.request() for non-standard verbs
    sendTimeout: Duration(seconds: 5),
    receiveTimeout: Duration(seconds: 5),
    extra: {'skipAuthInterceptor': true},
    validateStatus: (status) => true, // accept everything for this one call
  ),
);
```

Use this when *one specific call* needs to behave differently from the rest
of the app's traffic — e.g. a public endpoint that shouldn't get the auth
header, or a call that legitimately expects a plain-text response.

---

## 5. `Response<T>`

What every successful request method resolves to:

```dart
final response = await dio.get('top-headlines');
response.data;         // T — decoded body (Map/List/String/bytes/stream per responseType)
response.statusCode;   // int?
response.statusMessage;// String?
response.headers;      // Headers — response headers, case-insensitive lookup
response.requestOptions; // RequestOptions — the request that produced this response
response.isRedirect;   // bool
response.redirects;    // List<RedirectRecord>
response.extra;        // Map<String, dynamic> — mirrors RequestOptions.extra
```

`response.data` is `dynamic` unless you specify a generic type parameter
(`dio.get<Map<String, dynamic>>(...)`), which just narrows the static type —
Dio doesn't do model deserialization for you; that's what `fromJson` factories
are for (see the companion guide, §6-7).

---

## 6. Interceptors — the core extension mechanism

```dart
class MyInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // inspect/mutate the outgoing request
    handler.next(options);       // continue with (possibly modified) options
    // handler.resolve(response); // short-circuit: skip the network call entirely
    // handler.reject(dioException); // short-circuit: fail immediately
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    // inspect/mutate the incoming response
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // inspect/handle/transform an error
    handler.next(err);      // pass the error along
    // handler.resolve(fallbackResponse); // "recover" — treat as success instead
    // handler.reject(newErr);            // replace the error with a different one
  }
}

dio.interceptors.add(MyInterceptor());
dio.interceptors.addAll([interceptorA, interceptorB]);
```

Key mental model: **every interceptor's hook *must* call exactly one of
`handler.next / .resolve / .reject`**, or the request/response hangs forever
— Dio is waiting for that signal to know how to proceed.

- **`onRequest`** fires for every request, in the order interceptors were
  added. Typical uses: attach auth headers/tokens, add default query params,
  log the outgoing request, attach a trace/correlation ID.
- **`onResponse`** fires for every *successful* response, in **reverse**
  registration order (last-added runs first) — think of it like the response
  unwinding back out through the same layers the request went in through.
  Typical uses: unwrap an envelope (`{"data": {...}}` → just `{...}`), log the
  response, cache it.
- **`onError`** fires when a request fails for any reason (bad status per
  `validateStatus`, timeout, connection failure, cancellation). Typical uses:
  refresh an expired auth token and retry the original request, map raw
  errors to app-specific exception types, trigger a global "logged out"
  event on a `401`.

### Built-in interceptor: `LogInterceptor`

Dio ships a basic logger before you even reach for `pretty_dio_logger`:

```dart
dio.interceptors.add(LogInterceptor(
  request: true,
  requestHeader: true,
  requestBody: true,
  responseHeader: true,
  responseBody: true,
  error: true,
  logPrint: (obj) => print(obj), // customize the sink, e.g. send to a file
));
```

`pretty_dio_logger` (used in this project) is a drop-in replacement with
nicer, boxed console formatting — same idea, better output.

### `QueuedInterceptor`

A variant of `Interceptor` where each hook must call an async-friendly
`handler` and interceptors are guaranteed to run one at a time even under
concurrent requests — the standard base class for a **token-refresh**
interceptor (you don't want five requests racing to refresh the same expired
token simultaneously).

---

## 7. `pretty_dio_logger` — parameter reference

```dart
PrettyDioLogger(
  request: true,          // log a line for the outgoing request (method + uri)
  requestHeader: false,   // log request headers
  requestBody: false,     // log request body (query params + data)
  responseHeader: false,  // log response headers
  responseBody: true,     // log response body (the decoded data)
  error: true,            // log errors (DioException details)
  compact: true,          // dense single-block format vs. verbose multi-line
  maxWidth: 90,           // characters per line before wrapping in the box
  logPrint: (obj) => print(obj), // override the output sink
)
```

It's implemented as a normal `Interceptor` (see §6) — nothing magic, it just
formats what it sees in `onRequest`/`onResponse`/`onError` into readable
console boxes. Register it **after** any interceptor that mutates the request
(like an auth-header interceptor) if you want the logger to show the final,
fully-assembled request — interceptor order matters here exactly as described
in §6.

---

## 8. Errors — `DioException`

Every failure (network, timeout, bad status, cancellation) surfaces as a
`DioException` (Dio's `Exception` subtype; before Dio 5 it was called
`DioError`):

```dart
try {
  final response = await dio.get('...');
} on DioException catch (e) {
  e.type;             // DioExceptionType — see below
  e.message;           // String? human-readable message
  e.response;           // Response? — present for DioExceptionType.badResponse, holds status/body
  e.requestOptions;     // the request that failed
  e.error;              // the underlying original error object, if any
  e.stackTrace;
}
```

`DioExceptionType` values:

- `connectionTimeout` — exceeded `connectTimeout`.
- `sendTimeout` — exceeded `sendTimeout`.
- `receiveTimeout` — exceeded `receiveTimeout`.
- `badCertificate` — TLS/SSL certificate validation failed.
- `badResponse` — response received, but its status code failed
  `validateStatus` (e.g. a `401`/`404`/`500`). `e.response` is populated —
  this is usually where you read a server-provided error body.
- `cancel` — request was cancelled via a `CancelToken` (§9).
- `connectionError` — couldn't establish a connection at all (DNS failure, no
  network, connection refused) — distinct from a timeout.
- `unknown` — anything else (e.g. an error thrown inside your own code during
  request setup).

Handling `badResponse` specifically is the common case for API-key/auth
errors — e.g. `e.response?.statusCode == 401` means "bad or missing key."

---

## 9. `CancelToken` — cancelling in-flight requests

```dart
final cancelToken = CancelToken();

dio.get('slow-endpoint', cancelToken: cancelToken);

// elsewhere — e.g. user navigated away, or a widget was disposed
cancelToken.cancel('screen closed');
```

The pending `Future` completes with a `DioException` of type
`DioExceptionType.cancel`. Common use: cancel a search-as-you-type request
when the user types again before the previous one finished, or cancel
in-flight requests in a widget's `dispose()` to avoid a `setState` after
unmount.

---

## 10. `FormData` and file uploads

For `multipart/form-data` requests (file uploads, mixed text+file forms):

```dart
final formData = FormData.fromMap({
  'title': 'my file',
  'file': await MultipartFile.fromFile('/path/to/file.png', filename: 'file.png'),
});

await dio.post('/upload', data: formData);
```

- `FormData.fromMap` builds the multipart body; values can be plain strings,
  numbers, or `MultipartFile`s.
- `MultipartFile.fromFile(path, {filename, contentType})` reads a file from
  disk. `MultipartFile.fromBytes(bytes, {filename})` does the same from
  in-memory bytes (e.g. an image already loaded into a `Uint8List`).

Not used in this project (NewsAPI is read-only, GET-based), but this is the
standard "next thing you'll need" once a Dio-based app needs to submit
anything with a file attached.

---

## 11. Adapters and `HttpClientAdapter`

Dio delegates the actual socket-level work to an `HttpClientAdapter`. You
rarely touch this directly, but it's worth knowing it exists — it's the seam
where things like custom certificate pinning, proxy configuration, or
platform-specific HTTP stacks (e.g. swapping in `cupertino_http` /
`cronet_http` adapters on iOS/Android for better platform integration) get
configured:

```dart
(dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
  final client = HttpClient();
  client.badCertificateCallback = (cert, host, port) => false;
  return client;
};
```

---

## 12. Transformers

The `Transformer` is what turns raw response bytes into `response.data`
according to `responseType` (§3), and turns `data` you pass in into bytes to
send. The default `BackgroundTransformer` runs JSON encode/decode on a
background isolate for large payloads. You'd only replace this to support a
non-JSON serialization format (e.g. protobuf) end-to-end.

---

## 13. Quick-reference: what this project actually uses

To ground all of the above against the smaller subset actually exercised in
`lib/core/network/` and `lib/network/news_api_service.dart`:

- `Dio(BaseOptions(baseUrl, connectTimeout, receiveTimeout))` — §2, §3.
- `dio.interceptors.addAll([...])` with a custom `Interceptor` (`onRequest` +
  `handler.next`) and `PrettyDioLogger` — §6, §7.
- `dio.get(path, queryParameters: {...})` — §2.
- `response.data` read straight as decoded JSON (`Map`/`List`), no manual
  `jsonDecode` — §5.

Everything else in this document (errors, cancellation, file upload,
adapters, transformers) is intentionally *not* used yet — flagged here as
natural "next steps" once students are comfortable with the basics.
