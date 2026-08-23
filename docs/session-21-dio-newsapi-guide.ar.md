# الجلسة 21 — دمج Dio مع NewsAPI: شرح سطر بسطر

هذا المستند يشرح كل حاجة اتضافت في فرع `feature/newsapi-dio-integration`:
إيه المفهوم، ليه بنستخدمه، وإيه اللي بيعمله كل سطر في كل ملف اتغيّر. اقرأه
جنب الكود، مش بدل ما تقرأ الكود.

المستند المكمّل: `docs/dio-reference.ar.md` بيشرح مكتبة `Dio` نفسها
بالتفصيل (كل كلاس، كل باراميتر). المستند ده بيشرح إزاي استخدمناها في التطبيق.

> ملاحظة: كل أكواد Dart/YAML جوه بلوكات الكود اتسابت زي ما هي بالإنجليزي —
> الكود ميتترجمش. أي اسم متغير أو كلاس أو باراميتر مذكور جوه الشرح العربي
> اتحط بين علامتين (`` ` ``) عشان يفضل واضح ومنفصل عن الجملة العربية.

---

## 1. الصورة الكبيرة

قبل الفرع ده، التطبيق كان واجهة استاتيكية بالكامل: `CategoryModel.categories`
كانت ليست مكتوبة يدوي، شاشة تفاصيل الفئة كانت بتعرض 8 تابات وهمية باسم
"CNN"، وكل كارت خبر كان بيعرض نفس العنوان والكاتب والصورة الثابتة.

الفرع ده بيستبدل البيانات الوهمية بطلبات حقيقية لموقع
[newsapi.org](https://newsapi.org/docs)، باستخدام **`Dio`** كـ HTTP client.
تدفق البيانات دلوقتي بقى كده:

```
تضغط على فئة (category)
  -> GET /v2/top-headlines/sources?category=<id>      (المصادر الحقيقية للفئة دي)
  -> بناء تاب واحد لكل مصدر
  -> لكل تاب: GET /v2/top-headlines?sources=<sourceId>  (الأخبار الحقيقية للمصدر ده)
  -> عرض كل خبر جوه NewsItem card
```

اتقدّم 3 مفاهيم جديدة، وكل واحد منهم ليه ملف هو "الإجابة" عليه:

| الموضوع | الملف |
|---|---|
| إعداد Dio HTTP client | `lib/core/network/dio_client.dart` |
| Dio interceptors لحقن مفتاح الـ API | `lib/core/network/api_key_interceptor.dart` |
| PrettyDioLogger | برضو `lib/core/network/dio_client.dart` (بيتسجل هناك) |

باقي الملفات (الموديلات، السيرفس، تعديلات الواجهة) هي مجرد "أسلاك توصيل"
عشان الـ 3 حاجات دول يبقى ليهم شكل ملموس على شاشة حقيقية بدل ما يفضلوا
في REPL بس.

---

## 2. `pubspec.yaml`

```yaml
dependencies:
  dio: ^5.7.0
  pretty_dio_logger: ^1.4.0
```

- **`dio`** — مكتبة الـ HTTP client. بتيجي بدل ما كنت هتعمله بمكتبة
  `http` المدمجة في Dart أو بـ `HttpClient` الخام. `Dio` بيديك
  interceptors، وفك تشفير JSON تلقائي، ومهلات زمنية (timeouts)، وإلغاء
  طلبات، وكائنات أخطاء (error objects) أحسن بكتير من غيرها، كل ده من غير
  ما تعمل حاجة زيادة.
- **`pretty_dio_logger`** — مكتبة تانية (third-party) بتشتغل كـ interceptor
  لـ `Dio` وبتطبع كل request/response في الـ console بشكل منظم. مالهاش أي
  تأثير على سلوك التطبيق، بس بتأثر على اللي إنت شايفه وإنت شغال بس.

بعد ما نضيف المكتبتين دول، `flutter pub get` بينزّلهم ويحدّث `pubspec.lock`
(ملف القفل ده بيثبّت الإصدارات المحددة اللي اتحلّت عشان أي بيلد يبقى
نفسه بالظبط في كل مرة).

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

شرح سطر بسطر:

- `class ApiConstants {` — كلاس عادي بيتستخدم بس كـ "namespace" (مساحة
  أسماء) للثوابت (constants). مفيهوش بيانات خاصة بكائن (instance).
- `ApiConstants._();` — **constructor خاص (private) بدون اسم إضافي**
  (تحته سفلي `_` في الأول بيخلّيه خاص بالملف/المكتبة دي بس). بما إنه هو
  الـ constructor الوحيد وهو خاص، مفيش حد من برّه الملف يقدر يعمل
  `ApiConstants()`. الأسلوب ده هو الطريقة القياسية في Dart عشان تقول "الكلاس
  ده مش المفروض حد يعمل منه instance، هو مجرد حاوية للثوابت".
- `static const String baseUrl = ...` — كلمة `static` معناها إن المتغير ده
  تابع للكلاس مش لكائن معين (يعني بتنده عليه بـ `ApiConstants.baseUrl` من
  غير ما تعمل object). و`const` معناها إنه قيمة ثابتة وقت الـ compile —
  بتتخبز جوه التطبيق نفسه، مش بتتحسب وقت التشغيل. ده الـ base URL بتاع
  NewsAPI مع رقم النسخة (version)؛ كل endpoint بعد كده بيتبني نسبةً ليه.
- `apiKey` — المفتاح اللي NewsAPI بيتحقق بيه من كل طلب. اتسابت **عمداً كـ
  placeholder** في كل commit. المفتاح الحقيقي **ممنوع** يتعمله commit
  للـ git — أي حد يشوف الريبو (أو حتى الـ history بتاعه) ممكن يقرأ المفتاح
  ويستهلك الكوتة (quota) بتاعتك. كل طالب/مبرمج بيحط مفتاحه هو هنا **محلياً
  بس** وميعملش stage للتعديل ده أبداً.
- `topHeadlinesSources` / `topHeadlines` — الـ endpoint paths اللي التطبيق
  بيستخدمهم، اتحطوا كـ ثوابت (constants) بدل ما يتكرروا كـ strings سايبة
  جوه ملف الـ service. لو NewsAPI غيّرت أي path يوماً ما، هيبقى فيه مكان
  واحد بس تعدّل فيه.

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

ده الإجابة العملية على موضوع "Dio interceptors لحقن مفتاح الـ API".

- `class ApiKeyInterceptor extends Interceptor` — `Interceptor` هو كلاس
  مكتبة `Dio` بتوفره وفيه 3 دوال (methods) ممكن تعمل لها override:
  `onRequest`، `onResponse`، و`onError`. أي طلب/رد بيعدّي على `Dio`
  instance بيعدّي على كل الـ interceptors المسجلة عليه، بالترتيب. ده زي
  الـ middleware بتاعة Express أو OkHttp بس بنسخة `Dio`.
- `onRequest(RequestOptions options, RequestInterceptorHandler handler)` —
  الدالة دي بتتنفذ **قبل** ما الطلب يتبعت فعلياً على الشبكة. `options` هو
  الطلب اللي لسه بيتبني وممكن تعدّل فيه (method، path، headers، query
  params، body، إلخ). و`handler` هو الطريقة اللي بتقول بيها لـ `Dio` يعمل
  إيه بعد كده.
- `options.headers['X-Api-Key'] = ApiConstants.apiKey;` — بتعدّل في الطلب
  الخارج عشان تضيف HTTP header. NewsAPI بيقبل المفتاح إما كـ header
  (`X-Api-Key`) أو كـ query parameter (`apiKey=...`)؛ هنا استخدمنا الـ
  header عشان المفتاح ميبقاش ظاهر جوه كل URL بيتسجل أو يتخزن (cache).
- `handler.next(options);` — بيقول لـ `Dio` "كمّل معالجة الطلب ده
  بالـ options (اللي ممكن تكون اتعدلت)". النقطة دي مهمة جداً: لو نسيت تنده
  على `handler.next(options)` (أو `.resolve(...)`/`.reject(...)`)،
  **الطلب هيفضل معلّق للأبد** — مفيش حاجة بتقول لـ `Dio` كمّل.

النتيجة: بما إن الـ interceptor ده مسجل مرة واحدة على الـ `Dio` instance
المشترك (شوف القسم الجاي)، **كل طلب في التطبيق بيتحقن فيه المفتاح
أوتوماتيك** — `NewsApiService` مش محتاج يفكر في موضوع الـ auth خالص. ده
بالظبط الهدف من الـ interceptors: تسحب الحاجات اللي بتتكرر في كل مكان
(auth، logging، retry، تجديد التوكنز) بره كل نقطة نداء (call site) لوحدها.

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

ده الإجابة على "إعداد Dio HTTP client" — وهنا كمان بيتسجل الـ logger.

- `static Dio? _dio;` — متغير خاص (private)، static، وممكن يكون `null`.
  بيبدأ بـ `null`. هنا هيتخزن الـ `Dio` instance المشترك بعد ما يتبني
  مرة واحدة.
- `static Dio get instance { _dio ??= _build(); return _dio!; }` — ده
  **lazy singleton getter**. العلامة `??=` معناها "خصص القيمة بس لو كانت
  `null` حالياً". أول مرة أي حد يقرأ `DioClient.instance`، `_build()`
  بتتنفذ والنتيجة بتتخزن (cache)؛ أي نداء بعد كده بيرجّع نفس الـ `Dio`
  object على طول من غير ما يعيد البناء.
  الـ `_dio!` بتأكد إن القيمة مش `null` (آمن هنا لأن السطر اللي فوقه
  بيضمن كده).

  ليه singleton أصلاً؟ الـ `Dio` instance المفروض يتكرر استخدامه —
  لو عملت instance جديد لكل طلب هتحتاج تسجّل الـ interceptors من الأول في
  كل مرة، وهتخسر أي connection pooling الـ `Dio` أو الـ HTTP client
  اللي تحته بيعمله. الحل القياسي هو client واحد مشترك للتطبيق كله.

- `Dio(BaseOptions(...))` — بيبني الـ client. `BaseOptions` بيحمل
  إعدادات تنطبق على **كل** طلب بيتعمل بالـ instance ده، عشان كل نداء
  لوحده مايكررهاش:
  - `baseUrl` — بيتحط في أول أي path نسبي بتبعته لـ `.get()`، `.post()`،
    إلخ. علشان كده `NewsApiService` بيكتفي بـ
    `_dio.get('top-headlines')` بدل ما يكتب الـ URL كامل.
  - `connectTimeout` — قد إيه `Dio` هيستنى عشان يفتح اتصال TCP قبل ما
    يستسلم ويرمي `DioException`.
  - `receiveTimeout` — قد إيه `Dio` هيستنى جسم الرد (response body) عشان
    يوصل بالكامل بعد ما الاتصال يتم. الاتنين هنا 15 ثانية — وقت كافي
    لعرض على شبكة موبايل، بس مش طويل قوي عشان لو الشبكة واقعة الواجهة
    متعلقش للأبد.

- `dio.interceptors.addAll([...])` — `dio.interceptors` هو
  `List<Interceptor>` (تقنياً كائن `Interceptors`، بس بتتعامل معاه زي
  الليست). **الترتيب مهم**: الـ interceptors بتنفّذ `onRequest`
  بالترتيب اللي اتضافوا بيه، و`onResponse`/`onError` بترتيب **معكوس**
  (زي البصلة، طبقة جوه طبقة). هنا:
  1. `ApiKeyInterceptor()` بيتنفذ الأول في الطريق الخارج — بيحقن الـ
     header.
  2. `PrettyDioLogger(...)` بيتنفذ التاني — يعني وقت ما بيسجل الطلب،
     الـ header بتاع `X-Api-Key` يبقى موجود فعلاً وهيتطبع هو كمان
     (لازم تنبّه عليها في الحصة: متعملش شير للـ console ده وفيه مفتاح
     حقيقي).

  باراميترات `PrettyDioLogger` المستخدمة هنا:
  - `requestHeader: true` — يطبع الـ headers الخارجة (بما فيها المفتاح
    المحقون).
  - `requestBody: true` — يطبع جسم الطلب الخارج (فاضي في حالة الـ GET
    عندنا، بس هيبقى مهم أول ما تضيف POST).
  - `responseBody: true` — يطبع جسم الرد بصيغة JSON، عشان تشوف شكل
    البيانات الحقيقية اللي راجعة من NewsAPI في الـ console من غير ما
    تفتح أداة تانية زي Postman.
  - `compact: true` — شكل مضغوط في بلوك واحد بدل الشكل الافتراضي الطويل
    متعدد الأسطر بتاع `Dio`. شوف `docs/dio-reference.ar.md` عشان قائمة
    كل باراميترات المكتبة دي.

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

- `final String id; final String name;` — حقول ثابتة (immutable). رد
  `/top-headlines/sources` من NewsAPI فيه حقول تانية كتير
  (`description`، `url`، `category`، `language`، `country`) بس التطبيق
  محتاج بس `id` (بيتستخدم في طلب الأخبار) و`name` (بيتستخدم كاسم للتاب)،
  فده اللي اتعمله موديل بس. متعملش موديل لحقول مش هتستخدمها.
- `SourceModel({required this.id, required this.name});` — constructor
  باستخدام اختصار Dart `this.field`، والاتنين `required` لأنه مفيش قيمة
  افتراضية منطقية للاتنين.
- `factory SourceModel.fromJson(Map<String, dynamic> json)` —
  **factory constructor**: على عكس الـ constructor العادي، الـ factory
  ممكن يحتوي على منطق (logic) ومش لازم يرجّع instance جديد كل مرة (هنا
  دايماً بيرجّع، بس الآلية دي بتسمح بحاجات زي الـ caching أو رجوع نوع
  فرعي مختلف). ده الأسلوب القياسي في Dart لـ "ابنيلي object من JSON map
  اتفك تشفيره".
- `json['id'] as String` — رد NewsAPI بيتفك تشفيره تلقائي بواسطة `Dio`
  لـ `Map<String, dynamic>` (شوف القسم 8). الوصول للقيمة بالـ index
  بيرجّع `dynamic`، فـ `as String` بيحوّلها للنوع المتوقع. لو الحقل
  كان ناقص أو من نوع غلط، السطر ده هيرمي exception — بالعمد، لأن مصدر
  من غير `id` مشكلة تستاهل إنها تظهر بوضوح بدل ما تظهر كتاب فاضي بهدوء.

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

نفس نمط `SourceModel`، بس فيه فرق مهم: **الـ nullability** (إمكانية إن
القيمة تكون `null`).

- `String? author`، `String? description`، `String? urlToImage` —
  NewsAPI بيرجّع `null` للحقول دي كتير (وكالات الأنباء غالباً بتسيب
  الكاتب فاضي؛ كتير من المقالات مفيهاش صورة). لو عملنا الحقول دي
  non-nullable بقيمة افتراضية **جوه الموديل**، هنكون بنكدب على شكل
  البيانات الحقيقية اللي بتيجي من الـ API — طبقة الواجهة (UI) هي اللي
  المفروض تقرر إزاي تتعامل مع الفراغ ده (شوف القسم 10).
- `sourceName`، `title`، `url`، `publishedAt` اتعملهم موديل كـ
  `String` غير قابلة لـ `null`، بس لاحظ إن الـ parsing برضو بيحمي نفسه
  من الـ `null`: `(json['title'] as String?) ?? ''`. ده معناه: حوّل
  القيمة لـ `String?` قابلة للـ `null` الأول (آمن حتى لو الحقل ناقص أو
  `null`)، وبعدين `?? ''` بترجع سترينج فاضي كـ fallback. ده مختلف عن
  `json['title'] as String`، اللي كانت هترمي exception لو `title` جت
  `null`. الـ 4 حقول اللي "غالباً هتكون موجودة دايماً" بترجع سترينج
  فاضي بدل الكراش؛ الـ 3 حقول اللي معروف إن NewsAPI بتسيبها فاضية اتسابت
  `nullable` فعلاً عشان الواجهة تعرض fallback **مقصود** (زي "By:
  `<اسم المصدر>`") بدل سترينج فاضي.
- `json['source']?['name'] as String?` — `source` نفسه عبارة عن object
  متداخل (`{"id": ..., "name": ...}`) في رد الـ API، مش حقل مباشر.
  علامة `?.` (الوصول الآمن للـ null) معناها "لو `json['source']` كانت
  `null`، متحاولش حتى توصل لـ `['name']` — رجّع `null` على طول" بدل ما
  ترمي exception.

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

ده الملف الوحيد في التطبيق اللي بينده على `.get()` بتاع `Dio` مباشرةً —
أي شاشة تانية بتعدّي من خلاله بدل ما تلمس `Dio` بنفسها. ده حد فاصل
(boundary) اتعمل بالعمد: كود الواجهة (UI) مش المفروض يعرف حاجة عن HTTP
أو query params أو شكل الـ JSON.

- `final Dio _dio; NewsApiService(this._dio);` — الـ service بياخد
  الـ `Dio` instance بتاعه عن طريق **constructor injection** بدل ما
  ينده على `DioClient.instance` جوّاه هو نفسه. ده اللي بيخلّي ممكن إنك
  تدخّل `Dio` وهمي (mock) في تست من غير ما تلمس الكلاس ده خالص.
- `Future<List<SourceModel>> getSources({required String category}) async`
  — بترجّع `Future` لأن طلبات الشبكة async بطبيعتها؛ كلمة `async` بتسمح
  لجسم الدالة يستخدم `await` بدل ما يسلسل `.then()`.
- `await _dio.get(path, queryParameters: {...})` — بيبعت طلب GET لـ
  `baseUrl + path` (الـ `baseUrl` جاية من `BaseOptions` في القسم 5،
  فالنتيجة بتبقى `https://newsapi.org/v2/top-headlines/sources`).
  `queryParameters` هو `Map<String, dynamic>` بيعمله `Dio` URL-encode
  ويضيفه أوتوماتيك زي `?category=business` من غير ما تعمل concatenation
  يدوي للسترينج.
- `response.data` — الـ `Response.data` بتاعة `Dio` أصلاً **متفك
  تشفيرها**. بما إن نوع محتوى الرد (content-type) هو `application/json`،
  الـ transformer الافتراضي بتاع `Dio` يكون خلاص حوّل الرد لـ
  `Map<String, dynamic>` (أو `List` أو قيمة أولية)، من غير ما تحتاج
  تعمل `jsonDecode` يدوي في أي مكان في التطبيق.
- `response.data['sources'] as List` — NewsAPI بيغلّف المصفوفة تحت
  مفتاح `sources` (الشكل الكامل: `{"status": "ok", "sources": [...]}`).
  بيتحوّل لـ `List` خام الأول لأن نوع العناصر جواها `dynamic` لحد ما
  كل عنصر يتحول للنوع الصح.
- `.map((json) => SourceModel.fromJson(json as Map<String, dynamic>)).toList()`
  — بيحوّل كل عنصر JSON خام في الليست لـ `SourceModel` مضبوط النوع.
  الـ `.map` كسول (lazy)، فـ `.toList()` بيجبره ينفّذ فعلياً ويرجّع
  `List<SourceModel>` حقيقية.
- `getTopHeadlines` بتمشي بنفس الشكل بالظبط، بس على endpoint مختلف
  وquery param مختلف (`sources=<id>` بدل `category=<id>`) ومفتاح رد
  مختلف (`articles` بدل `sources`).

**ليه `sources=` بدل `country=`+`category=` لجلب قائمة الأخبار:**
`top-headlines?country=us&category=X` ممكن يرجّع `200 OK` بمصفوفة
`articles` فاضية تماماً لبعض تركيبات الفئة/المفتاح — يعني شاشة فاضية
بهدوء من غير أي خطأ، مش كويسة أبداً في عرض حي (live demo). لما تجيب
الأخبار بالمصدر (`sources`) اللي رجع من الـ endpoint التاني، بتتجنب
المشكلة دي تماماً، وكمان ده اللي بيخلي التابات ليها معنى فعلاً (كل تاب
بيمثّل مصدر نشر معين، مش مجرد "دولة/فئة" عامة).

---

## 9. `lib/ui/categories_details/categories_details_content.dart`

كان قبل كده `StatelessWidget` وفيه `List<String> sources` ليست مكتوبة
يدوي (`["CNN", "CNN", ...]`). دلوقتي:

```dart
class CategoriesDetailsContent extends StatefulWidget {
  final CategoryModel category;
  const CategoriesDetailsContent({super.key, required this.category});
  @override
  State<CategoriesDetailsContent> createState() => _CategoriesDetailsContentState();
}
```

- اتحوّل من `StatelessWidget` لـ `StatefulWidget` لأنه دلوقتي محتاج
  **يحتفظ بـ `Future`** عبر إعادات البناء (rebuilds) (شوف تحت) —
  الـ stateless widgets بتعيد بناء الـ `build()` بتاعتها من الصفر كل
  مرة من غير ما تفتكر حاجة بين المرات، وده كان هيعني إن منطق الجلب
  (fetch) لو كان جوه `build()` كان هيتكرر تنفيذ الطلب على السيرفر مع كل
  إعادة بناء.
- `final CategoryModel category;` — الـ widget دلوقتي بياخد الفئة اللي
  اتضغط عليها كـ باراميتر إلزامي في الـ constructor بدل ما يفترض
  حاجة معينة يعرضها.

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

- `NewsApiService(DioClient.instance)` — هنا بالظبط بيتسلم الـ singleton
  المشترك بتاع `Dio` من القسم 5 للـ service.
- `late Future<List<SourceModel>> _sourcesFuture;` — كلمة `late` لأنه
  مش بياخد قيمة وقت التعريف؛ بياخدها جوه `initState`. تعريفه كـ حقل
  (field) في الكلاس (مش متغير محلي جوه `build`) هو اللي بيمنع إعادة
  الجلب مع كل إعادة بناء — `initState` بتتنفذ مرة واحدة بالظبط في عمر
  الـ widget instance ده.
- `initState()` — دالة من دورة حياة (lifecycle) الـ `State`، بتتنفذ
  مرة واحدة، فوراً بعد ما الـ widget يتحط في شجرة الواجهة (tree)، وقبل
  أول `build()`. تنفيذ طلب الشبكة هنا (مش جوه `build()`) هو الأسلوب
  القياسي في Flutter لـ "اجلب البيانات مرة واحدة أول ما الشاشة تظهر".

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

- `FutureBuilder<List<SourceModel>>` — widget في Flutter بيعيد بناء
  نفسه بناءً على حالة `Future`: قيد الانتظار، فيه خطأ، أو خلص وفيه
  بيانات. ده الجسر القياسي بين مصدر بيانات async وإعادة بناء الـ
  widgets بشكل متزامن (synchronous)، من غير ما تعمل `setState` بنفسك
  يدوياً.
- `snapshot.connectionState == ConnectionState.waiting` — `true`
  طول ما الـ future لسه ما خلصش → يظهر spinner.
- `snapshot.hasError` — `true` لو الـ future خلص عن طريق إنه **رمى
  exception** (زي `DioException` بسبب timeout، أو 401 بسبب مفتاح غلط،
  أو فشل تحويل نوع بسبب JSON غير متوقع). `snapshot.error` بيحمل الكائن
  اللي اترمى، وبيتحط مباشرة جوه نص الخطأ (مناسب لعرض تعليمي؛ تطبيق
  حقيقي هيحتاج يحوّل كل نوع exception لرسالة أوضح للمستخدم).
- `snapshot.data ?? []` — أول ما يخلص من غير خطأ، `snapshot.data`
  بيحمل الـ `List<SourceModel>` اللي الـ future وصل لها. الـ `?? []`
  إجراء احترازي (نظام الأنواع بيسمح إن `data` تكون `null` حتى في حالة
  الاكتمال).
- التحقق من الليست الفاضية — بيتعامل مع حالة "200 OK بس فعلاً مفيش
  حاجة اترجعت" كحالة منفصلة عن حالتي التحميل والخطأ، عشان محدش يلخبط
  بينهم.
- `DefaultTabController(length: sources.length, ...)` — نفس الـ widget
  بتاع النسخة الاستاتيكية الأصلية، بس دلوقتي مربوط بالليست الحقيقية
  متغيرة الطول بدل رقم `8` ثابت.
- `sources.map((source) => Tab(text: source.name)).toList()` — تاب
  واحد لكل اسم مصدر حقيقي (زي "BBC News"، "CNN"، "Reuters" — أياً كان
  اللي عند NewsAPI فعلاً للفئة دي)، بدل النسخة القديمة اللي كانت بتلف
  على ليست وهمية بتتكرر فيها "CNN".
- `NewsListview(newsApiService: _newsApiService, sourceId: source.id)`
  — عرض ليست واحد لكل تاب، وكل واحد بيتقال له بالظبط أي مصدر يجيب
  أخباره. تمرير `_newsApiService` من فوق (بدل ما كل `NewsListview` تبني
  نسخة `service` بتاعتها) معناه إن كل التابات بتشارك نفس الـ
  service/الـ `Dio` instance — client واحد، مجموعة interceptors واحدة،
  للشاشة كلها.

---

## 10. `lib/ui/categories_details/news_listView.dart`

كان قبل كده `StatelessWidget` بيكرر `NewsItem()` ثابت `sources.length`
مرة، من غير ما ياخد باله فعلياً من المصدر الحقيقي لكل تاب (باج في
النسخة الوهمية الأصلية — كل تاب كان بيعرض نفس البيانات الوهمية بالظبط).
دلوقتي:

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

الملف ده بيعكس نمط القسم 9 بالظبط، بس على مستوى شاشة أصغر:

- نفس التحويل من `StatelessWidget` لـ `StatefulWidget`، ونفس السبب
  (محتاج `initState` عشان يجيب البيانات مرة واحدة بالظبط لكل تاب، مش
  مع كل إعادة بناء — كل عنصر (child) جوه `TabBarView` أصلاً بيتبني
  مرة واحدة بس وبيفضل محتفظ بحالته بواسطة `DefaultTabController`، وده
  كمان بيمنع إعادة الجلب في كل مرة ترجع فيها لتاب زرته قبل كده).
- `widget.newsApiService.getTopHeadlines(sourceId: widget.sourceId)` —
  كل تاب بيجيب أخبار خاصة **بمصدره هو بالظبط**، وده اللي بيصلّح الباج
  الأصلي اللي كل تاب كان فيه بيعرض نفس الليست.
- نفس حالات `FutureBuilder` (انتظار/خطأ/فاضي/بيانات) زي القسم 9، بس
  على مستوى عنصر الليست بدل مستوى التاب بار كله — يعني لو أخبار مصدر
  واحد فشلت، التاب ده بس هو اللي هيعرض خطأ، والباقي مش هيتأثر.
- `ListView.separated(itemBuilder: ..., separatorBuilder: ...,
  itemCount: articles.length)` — نفس الشكل من النسخة الأصلية، بس
  دلوقتي مربوط بـ `articles.length` (رقم حقيقي متغير) بدل
  `sources.length` (كان دايماً نفس الرقم الوهمي `8`)، و
  `NewsItem(article: articles[index])` دلوقتي بيمرر بيانات حقيقية لكل
  كارت بدل ما يبني widget فاضي بلا باراميترات.

---

## 11. `lib/ui/categories_details/news_item.dart`

كان قبل كده بيثبّت عنوان معين، وكاتب معين، ووقت ثابت ("15 minutes
ago")، وكان دايماً بيحمّل نفس صورة الـ asset المحلية. دلوقتي بياخد
`ArticleModel` حقيقي:

```dart
class NewsItem extends StatelessWidget {
  final ArticleModel article;
  const NewsItem({super.key, required this.article});
```

- فضل `StatelessWidget` — الـ widget ده مالوش أي حالة (state) خاصة
  بيه، هو بس بيعرض أي `ArticleModel` بيتديله. كل شغل الـ async بيحصل
  في مستوى أعلى جوه `NewsListview`.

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

- `article.urlToImage == null` — زي ما اتقال في القسم 7، `urlToImage`
  فعلاً nullable في الموديل لأن NewsAPI بتسيبها فاضية كتير. لما تكون
  `null`، مفيش أصلاً URL نحاول نحمّله، فالفرع ده بيروح على طول للصورة
  المحلية البديلة (`assets/images/news_img.png`، نفس الصورة اللي
  النسخة الوهمية القديمة كانت بتستخدمها دايماً).
- `Image.network(article.urlToImage!, ...)` — لما يكون فيه URL فعلاً،
  يتحمّل من الشبكة. علامة `!` آمنة هنا تحديداً لأن الفرع ده محمي بشرط
  `== null` فوق — نظام الأنواع مش قادر يستنتج كده لوحده جوه الـ ternary،
  فالـ `!` هنا بتوثّق إننا "لسه أثبتنا إن القيمة مش null".
- `errorBuilder: (context, error, stackTrace) => Image.asset(...)` —
  بيتعامل مع حالة فشل تانية مختلفة: الـ URL موجود (مش `null`) بس تحميل
  الصورة فشل (لينك ميت، مشكلة شبكة، 404). من غيره، URL صورة معطوب كان
  هيظهر أيقونة الصورة المكسورة الافتراضية بتاعة Flutter (X أحمر).
  ده مسار fallback تاني منفصل عن التحقق من الـ null فوق، والاتنين
  بيوصلوا لنفس الصورة البديلة.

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

- `article.title` — عنوان حقيقي بدل قصة الـ canyoneering الثابتة.
- `article.author ?? article.sourceName` — لما `author` تكون `null`
  (حالة شائعة)، يظهر بدلها اسم المصدر (زي "By : Reuters") بدل ما
  يظهر لايبل "By :" فاضي. ده قرار الـ fallback على مستوى الواجهة اللي
  القسم 7 سابه بالعمد لطبقة الواجهة بدل ما يحطه كـ قيمة افتراضية جوه
  الموديل.
- `article.publishedAt.split('T').first` — `publishedAt` الجاي من
  NewsAPI هو timestamp بصيغة ISO-8601، زي
  `"2026-08-11T14:32:00Z"`. `.split('T')` بيقسّمه لـ
  `["2026-08-11", "14:32:00Z"]`؛ `.first` بياخد جزء التاريخ بس. ده بديل
  بسيط ومقصود للوقت النسبي الثابت في النسخة الأصلية ("15 minutes ago")
  — عمل تنسيق وقت نسبي فعلي كويس (زي "3 hours ago" حقيقية) محتاج
  مكتبة زي `timeago`، وده خارج نطاق الحصة دي اللي مركزة على `Dio`.
  يستاهل تتكلم عنها للطلاب كـ "نقطة ممكن توسّعوا فيها" مش كـ فيتشر
  خلصان.

---

## 12. `lib/ui/screens/home_screen.dart`

سطر واحد بس اتغيّر:

```dart
body: selectedCategory == null
    ? CategoriesContent(onCategoryClicked: onCategoryClicked)
    : CategoriesDetailsContent(category: selectedCategory!),
```

قبل كده كان بينده على `CategoriesDetailsContent()` من غير أي
باراميترات. توصيلة الضغط على الفئة (`onCategoryClicked`،
`setState(() => selectedCategory = category)`) كانت موجودة أصلاً قبل
الفرع ده — ده مجرد تبديل جسم الشاشة (body) بشرط، مش
`Navigator.push`. الفجوة الوحيدة كانت إن `CategoriesDetailsContent` ما
كانتش عارفة **أي فئة** اتضغطت؛ دلوقتي بعد ما بقى محتاج باراميتر
`category` (القسم 9)، `selectedCategory!` (مش `null` لأن الفرع ده من
الـ ternary بيتنفذ بس لما ماتكونش `null`) بتتمرر للـ widget.

---

## 13. إيه اللي المفروض تعرضه لايف

1. افتح الـ console، اضغط على فئة، ووري الطلاب مخرجات
   `PrettyDioLogger`: الـ URL بتاع الطلب، والـ header `X-Api-Key`
   المحقون، ورد الـ JSON الخام — ده بيربط القسم 4 (interceptor)
   والقسم 5 (logger) مباشرة بحاجة شايفينها بعنيهم.
2. غيّر المفتاح مؤقتاً في `api_constants.dart` (`"bad-key"`) ووري
   خطأ `401` وهو ظاهر عن طريق `snapshot.hasError` في الواجهة — ده
   بيوضّح السلسلة كاملة: interceptor ← `Dio` ← `DioException` ←
   `FutureBuilder`.
3. اختار فئة/مصدر معروف إن فيهم مقالات بـ `author` أو `urlToImage`
   بـ `null`، ووري إن واجهة الـ fallback مش بتعمل كراش — ده بيربط
   بقرار جعل الحقول nullable في الموديل (القسم 7).

