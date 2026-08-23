# مرجع Dio — كل مفهوم، كل باراميتر

مرجع مستقل لمكتبة [`dio`](https://pub.dev/packages/dio) (ومكتبة
`pretty_dio_logger` المكملة ليها والمستخدمة في المشروع ده). اتكتب لغرض
تعليمي: بيشرح إيه اللي موجود وليه، مش بس استخدامنا ليه في التطبيق ده.
لإزاي التطبيق بالتحديد بيستخدم `Dio`، شوف
`docs/session-21-dio-newsapi-guide.ar.md`.

النسخة اللي المرجع ده بيتكلم عنها: `dio: ^5.7.0`.

> ملاحظة: كل بلوكات الكود اتسابت بالإنجليزي زي ما هي. أي اسم كلاس أو
> دالة أو باراميتر مذكور جوه الشرح العربي اتحط بين علامتين (`` ` ``)
> عشان يفضل واضح ومنفصل عن السياق العربي.

---

## 1. ليه `Dio` بدل `package:http`؟

مكتبة `http` المدمجة في Dart بسيطة: بتديك `get`/`post`/إلخ و`Response`
فيه body على هيئة سترينج. `Dio` بيضيف، من غير ما تعمل حاجة زيادة:

- **Interceptors** — تقدر تتدخل في كل request/response/error (auth،
  logging، retry، تجديد توكنز) من غير ما تلمس نقاط النداء (call sites).
- **فك تشفير JSON تلقائي** — `response.data` بيبقى خلاص `Map`/`List`،
  مش سترينج خام لازم تعمله `jsonDecode` بنفسك.
- **مهلات زمنية (timeouts)** مدمجة في الإعدادات (مكتبة `http` محتاجة
  تلف الطلبات بـ `.timeout()` يدوي).
- **نوع خطأ غني (`DioException`)** بيفرّق بين timeout وrد سيء وإلغاء
  وخطأ اتصال، بدل exception عام واحد.
- **إلغاء الطلبات** عن طريق `CancelToken`.
- دعم مدمج لـ **FormData / رفع ملفات** (multipart requests).
- إعدادات **على مستوى الـ client كله + على مستوى الطلب الواحد** — تظبط
  حاجة مرة واحدة على الـ client، وتغيّرها لطلب واحد بس لو محتاج.

المقابل (tradeoff): هي مكتبة خارجية (third-party) (مش جزء من نواة
Dart/Flutter)، ومساحتها أكبر — وده بالظبط سبب إن المرجع ده مستحق إنه
يتكتب لوحده.

---

## 2. كلاس `Dio`

```dart
final dio = Dio(); // uses default BaseOptions
final dio = Dio(BaseOptions(...)); // customized
```

`Dio` هو الـ client object. عادةً بتعمل **instance واحد لكل backend/base
URL مختلف** وتستخدمه في كل مكان (شوف القسم 3 ليه).

### دوال الطلب الأساسية

كل الدوال دي بترجّع `Future<Response<T>>` وشكلها متشابه: path (بيتبني
على `baseUrl` لو نسبي)، وquery parameters اختيارية، وbody اختياري،
وباراميترات `Options` اختيارية على مستوى الطلب الواحد.

| الدالة | الاستخدام المعتاد |
|---|---|
| `dio.get(path, {queryParameters, options, cancelToken, onReceiveProgress})` | قراءة بيانات، من غير body |
| `dio.post(path, {data, queryParameters, options, cancelToken, onSendProgress, onReceiveProgress})` | إنشاء، وليها body |
| `dio.put(path, {data, queryParameters, options, ...})` | تحديث كامل، وليه body |
| `dio.patch(path, {data, queryParameters, options, ...})` | تحديث جزئي، وليه body |
| `dio.delete(path, {data, queryParameters, options, ...})` | حذف، الـ body غالباً بيتشال |
| `dio.head(path, {...})` | headers بس، من غير body |
| `dio.request(path, {data, queryParameters, options: Options(method: 'CUSTOM')})` | مخرج طوارئ لأي حاجة مش موجودة فوق |
| `dio.download(urlPath, savePath, {onReceiveProgress, ...})` | تحميل رد وحفظه في ملف مباشرة |
| `dio.fetch(RequestOptions)` | أدنى مستوى — أغلب الدوال التانية بتبني `RequestOptions` وبعدين تنده على دي |

كل واحدة من الدوال دي بتعدّي في النهاية عبر سلسلة الـ interceptors
(القسم 6) قبل ما الطلب يخرج من الجهاز، ومرة تانية في طريق الرجوع بتاع
الرد.

### باراميترات مشتركة بين دوال الطلب

- **`data`** — جسم الطلب (body). ممكن يكون `Map` (وقتها `Dio` بيعمله
  JSON encode تلقائي)، أو `String`، أو `List<int>` (بايتات خام)، أو
  `Stream<List<int>>`، أو `FormData` (القسم 8).
- **`queryParameters`** — `Map<String, dynamic>` بيتضاف للـ URL على
  هيئة `?key=value&key2=value2`. `Dio` بيعمل URL-encode للقيم
  أوتوماتيك. القيم اللي `null` عادةً بيتم تجاهلها؛ قيم من نوع `List`
  بتتكرر (`?tag=a&tag=b`) حسب إعدادات `ListFormat`.
- **`options`** — كائن `Options` (القسم 5) خاص بطلب واحد بس، بتستخدمه
  عشان تغيّر الـ headers أو نوع المحتوى أو نوع الرد إلخ **للطلب ده
  بس** من غير ما تلمس `BaseOptions`.
- **`cancelToken`** — كائن `CancelToken` (القسم 9) بيسمحلك تلغي الطلب
  ده تحديداً وهو لسه شغال من أي مكان تاني في الكود.
- **`onSendProgress` / `onReceiveProgress`** — دوال من نوع
  `void Function(int count, int total)` لعرض تقدّم الرفع/التحميل
  (progress bars).

---

## 3. `BaseOptions` — إعدادات على مستوى الـ client كله

بتتمرر مرة واحدة، لـ `Dio(BaseOptions(...))`، وبتتطبق على كل طلب
بيتعمل بالـ instance ده (إلا لو اتغيّرت لطلب معين عن طريق `Options`).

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

شرح كل حقل:

- **`baseUrl`** — البادئة (prefix) اللي بتتحط في أول أي path نسبي في
  الطلب. أكبر سبب لإنك تظبط client مشترك بدل ما تنده على دوال HTTP خام
  في كل مكان: كل نقطة نداء بتبقى بس الـ path.
- **`connectTimeout`** — أقصى وقت لفتح الاتصال. بيرمي `DioException`
  بنوع `type: DioExceptionType.connectionTimeout` لو اتعدّى.
- **`receiveTimeout`** — أقصى وقت لاستقبال جسم الرد بعد ما الاتصال
  يتم. `DioExceptionType.receiveTimeout` لو اتعدّى.
- **`sendTimeout`** — أقصى وقت **لبعت** جسم الطلب (مهم لو بترفع ملف
  كبير). `DioExceptionType.sendTimeout` لو اتعدّى.
- **`headers`** — `Map<String, dynamic>` بيتضاف لكل طلب. مكان كويس
  لحاجات زي `Accept: application/json` اللي معمرها متتغير؛ headers
  خاصة بكل طلب أو توكن الـ auth الأفضل تحطها في interceptor بدل كده
  (لأنها بتتغير وقت التشغيل).
- **`queryParameters`** — بتتضاف لكل طلب في الـ query string. نادراً
  ما تُستخدم على مستوى `BaseOptions` (استخدام مفتاح API كـ query
  parameter هنا استخدام شرعي، رغم إن الـ header عن طريق interceptor
  عادةً أنضف).
- **`contentType`** — قيمة `Content-Type` الافتراضية لجسم الطلبات.
- **`responseType`** — إزاي يتفهم البايتات الخام بتاعة الرد:
  - `ResponseType.json` (الافتراضي) — فك التشفير كـ JSON لـ
    `Map`/`List`/قيمة أولية.
  - `ResponseType.plain` — يفضل كـ `String`.
  - `ResponseType.bytes` — يفضل كـ `Uint8List` خام (زي تحميل ملف).
  - `ResponseType.stream` — بيتعرض كـ `ResponseBody` stream (مثلاً
    تحميلات كبيرة عايز توصلها لمكان تاني من غير ما تحطها كلها في
    الذاكرة).
- **`validateStatus`** — دالة `bool Function(int? status)` بتحدد أي
  status codes بتتعامل كـ "نجاح" (مش هترمي exception). الافتراضي
  بيرفض `>= 400`. غيّرها لو عايز تتعامل مع ردود 4xx عن طريق
  `response.data` بدل ما تمسك `DioException` — اختيار أسلوب شرعي، رغم
  إن مسار الـ interceptor/الـ exception أقرب للأسلوب المتعارف عليه
  (idiomatic) للأخطاء الحقيقية.
- **`followRedirects`** / **`maxRedirects`** — هل يتبع إعادة التوجيه
  (redirects) أوتوماتيك، وكام مرة بالحد الأقصى.
- **`receiveDataWhenStatusError`** — هل يفضل يفك تشفير/يرفق جسم الرد
  حتى لو `validateStatus` رفضت الـ status code (مفيدة — ردود الأخطاء
  غالباً فيها جسم JSON مفيد، زي `{"message": "invalid key"}`).
- **`extra`** — `Map<String, dynamic>` حرة تقدر تحط فيها أي حاجة وقت
  إنشاء الطلب وتقراها تاني جوه interceptor (زي "متعملش auth للطلب ده"،
  "الطلب ده متسجلوش في اللوج").
- **`listFormat`** — إزاي قيمة من نوع `List` جوه `queryParameters`
  بتتحول لسترينج: `multi` (`?a=1&a=2`)، `multiCompatible`، `csv`
  (`?a=1,2`)، `ssv`، `tsv`، `pipes`.

---

## 4. `Options` — تعديلات على مستوى الطلب الواحد

نفس شكل كتير من حقول `BaseOptions`، بس محصورة على طلب واحد بس:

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

استخدمها لما **طلب واحد بالتحديد** محتاج يتصرف مختلف عن باقي حركة
التطبيق — زي endpoint عام مش المفروض ياخد header الـ auth، أو طلب
فعلاً بيتوقع رد نص عادي (plain text).

---

## 5. `Response<T>`

ده اللي بترجع بيه كل دالة طلب ناجحة:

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

`response.data` نوعها `dynamic` إلا لو حددت generic type parameter
(`dio.get<Map<String, dynamic>>(...)`)، وده بس بيضيّق النوع وقت الـ
compile — `Dio` مش بيعمل deserialization للموديلات بدالك، ده شغل
الـ `fromJson` factory constructors (شوف المرجع المكمّل، القسم 6-7).

---

## 6. الـ Interceptors — آلية التوسعة الأساسية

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

الفكرة الأساسية اللي لازم تفهمها: **كل دالة (hook) في الـ interceptor
لازم تنده على واحدة بس من `handler.next / .resolve / .reject`**، وإلا
الطلب/الرد هيفضل معلّق للأبد — `Dio` بيستنى الإشارة دي عشان يعرف
يكمل إزاي.

- **`onRequest`** بتتنفذ لكل طلب، بالترتيب اللي الـ interceptors
  اتضافوا بيه. استخدامات معتادة: إضافة headers/توكنز الـ auth، إضافة
  query params افتراضية، تسجيل الطلب الخارج، إضافة trace/correlation
  ID.
- **`onResponse`** بتتنفذ لكل رد **ناجح**، بترتيب **معكوس** (آخر
  واحد اتضاف بيتنفذ الأول) — فكّر فيها زي رد بيرجع طالع من نفس الطبقات
  اللي الطلب دخل منها. استخدامات معتادة: فك تغليف رد (envelope) (زي
  `{"data": {...}}` → `{...}` بس)، تسجيل الرد، عمل cache له.
- **`onError`** بتتنفذ لما طلب يفشل لأي سبب (status سيء حسب
  `validateStatus`، timeout، فشل اتصال، إلغاء). استخدامات معتادة:
  تجديد توكن auth منتهي وإعادة إرسال الطلب الأصلي، تحويل الأخطاء الخام
  لأنواع exceptions خاصة بالتطبيق، إطلاق حدث "تسجيل خروج" عام لما يوصل
  رد `401`.

### interceptor مدمج: `LogInterceptor`

`Dio` بيجيلك بلوجر بسيط حتى قبل ما توصل لـ `pretty_dio_logger`:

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

`pretty_dio_logger` (المستخدمة في المشروع ده) هي بديل جاهز بس بشكل
console منظم في صندوق أوضح — نفس الفكرة، بس مخرج (output) أحسن.

### `QueuedInterceptor`

نسخة تانية من `Interceptor` كل دالة (hook) فيها لازم تنده على
`handler` متوافق مع الـ async، ومضمون إن الـ interceptors تتنفذ واحد
واحد حتى لو فيه طلبات متزامنة (concurrent) — الكلاس الأساسي القياسي
لبناء **interceptor لتجديد التوكن** (مش عايز 5 طلبات يتسابقوا على
تجديد نفس التوكن المنتهي في نفس الوقت).

---

## 7. `pretty_dio_logger` — مرجع الباراميترات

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

هي في الأصل مجرد `Interceptor` عادي (شوف القسم 6) — مفيهاش أي سحر،
بس بتنسّق اللي بتشوفه في `onRequest`/`onResponse`/`onError` في صناديق
واضحة للقراءة في الـ console. سجّلها **بعد** أي interceptor بيعدّل
الطلب (زي interceptor مفتاح الـ auth) لو عايز الـ logger يعرض الطلب
النهائي الكامل بعد كل التعديلات — الترتيب هنا مهم بالظبط زي ما اتشرح
في القسم 6.

---

## 8. الأخطاء — `DioException`

أي فشل (شبكة، timeout، رد سيء، إلغاء) بيظهر كـ `DioException` (نوع
الـ `Exception` بتاع `Dio`؛ قبل نسخة `Dio` 5 كان اسمها `DioError`):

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

قيم `DioExceptionType`:

- `connectionTimeout` — اتعدّى `connectTimeout`.
- `sendTimeout` — اتعدّى `sendTimeout`.
- `receiveTimeout` — اتعدّى `receiveTimeout`.
- `badCertificate` — فشل التحقق من شهادة TLS/SSL.
- `badResponse` — الرد وصل، بس الـ status code بتاعه فشل في
  `validateStatus` (زي `401`/`404`/`500`). `e.response` بتكون
  متعبية — غالباً هنا بتقرأ جسم خطأ من السيرفر.
- `cancel` — الطلب اتلغى عن طريق `CancelToken` (القسم 9).
- `connectionError` — مقدرش يعمل اتصال أصلاً (فشل DNS، مفيش شبكة،
  اتصال مرفوض) — مختلفة عن الـ timeout.
- `unknown` — أي حاجة تانية (زي exception اترمى جوه كودك إنت وقت
  تجهيز الطلب).

التعامل مع `badResponse` تحديداً هو الحالة الشائعة لأخطاء مفتاح
الـ API/الـ auth — زي `e.response?.statusCode == 401` بتعني "المفتاح
غلط أو ناقص".

---

## 9. `CancelToken` — إلغاء الطلبات وهي شغالة

```dart
final cancelToken = CancelToken();

dio.get('slow-endpoint', cancelToken: cancelToken);

// elsewhere — e.g. user navigated away, or a widget was disposed
cancelToken.cancel('screen closed');
```

الـ `Future` المعلّقة بتخلص بـ `DioException` من نوع
`DioExceptionType.cancel`. استخدام شائع: إلغاء طلب بحث (search-as-you-type)
لما المستخدم يكتب تاني قبل ما الطلب اللي قبله يخلص، أو إلغاء الطلبات
الشغالة جوه `dispose()` بتاعة widget عشان تتجنب نداء `setState` بعد
ما الـ widget يتشال.

---

## 10. `FormData` ورفع الملفات

لطلبات `multipart/form-data` (رفع ملفات، فورمات فيها نص وملفات مع
بعض):

```dart
final formData = FormData.fromMap({
  'title': 'my file',
  'file': await MultipartFile.fromFile('/path/to/file.png', filename: 'file.png'),
});

await dio.post('/upload', data: formData);
```

- `FormData.fromMap` بيبني جسم الـ multipart؛ القيم ممكن تكون سترينج
  عادي، أو أرقام، أو `MultipartFile`.
- `MultipartFile.fromFile(path, {filename, contentType})` بيقرأ ملف
  من الديسك. `MultipartFile.fromBytes(bytes, {filename})` بتعمل نفس
  الحاجة من بايتات في الذاكرة (زي صورة اتحمّلت خلاص جوه `Uint8List`).

مش مستخدمة في المشروع ده (NewsAPI للقراءة بس، مبني على GET)، بس ده
"الحاجة الجاية" القياسية أول ما تطبيق مبني على `Dio` يحتاج يرفع أي
حاجة معاها ملف مرفق.

---

## 11. الـ Adapters وكلاس `HttpClientAdapter`

`Dio` بيفوّض الشغل الفعلي على مستوى الـ socket لكائن اسمه
`HttpClientAdapter`. نادراً ما تلمسه مباشرة، بس يستاهل تعرف إنه
موجود — هو النقطة (seam) اللي حاجات زي certificate pinning أو إعدادات
الـ proxy أو مكتبات HTTP خاصة بكل منصة (زي استبدال adapters بـ
`cupertino_http` / `cronet_http` على iOS/Android لتكامل أفضل مع
المنصة) بتتظبط فيها:

```dart
(dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
  final client = HttpClient();
  client.badCertificateCallback = (cert, host, port) => false;
  return client;
};
```

---

## 12. الـ Transformers

الـ `Transformer` هو اللي بيحوّل بايتات الرد الخام لـ `response.data`
حسب `responseType` (القسم 3)، وبيحوّل الـ `data` اللي بتبعتها لبايتات
عشان تتبعت. الـ `BackgroundTransformer` الافتراضي بيشغّل encode/decode
بتاع الـ JSON على isolate منفصل (background) للبيانات الكبيرة. ما
كنتش تحتاج تغيّره إلا لو محتاج تدعم صيغة تسلسل (serialization) غير
JSON من طرف لطرف (زي protobuf مثلاً).

---

## 13. مرجع سريع: إيه اللي المشروع ده فعلاً بيستخدمه

عشان تربط كل اللي فوق بالجزء الأصغر اللي فعلاً مستخدم في
`lib/core/network/` و`lib/network/news_api_service.dart`:

- `Dio(BaseOptions(baseUrl, connectTimeout, receiveTimeout))` — القسم
  2، القسم 3.
- `dio.interceptors.addAll([...])` مع `Interceptor` مخصص (`onRequest`
  + `handler.next`) و`PrettyDioLogger` — القسم 6، القسم 7.
- `dio.get(path, queryParameters: {...})` — القسم 2.
- `response.data` بيتقرأ مباشرة كـ JSON متفكوك التشفير
  (`Map`/`List`)، من غير `jsonDecode` يدوي — القسم 5.

كل حاجة تانية في المستند ده (الأخطاء، الإلغاء، رفع الملفات،
الـ adapters، الـ transformers) مش مستخدمة لسه بالعمد — اتحطت هنا
كـ "خطوات جاية" طبيعية أول ما الطلاب يبقوا مرتاحين مع الأساسيات.

