# الجلسة 22 — طبقة البيانات، الـ Repository Pattern، Hive CE، الـ Dependency Injection و الـ Singleton

المستند ده بيشرح كل حاجة اتضافت في الجلسة دي: يعني إيه كل مفهوم، وليه موجود،
وإيه اللي بيعمله كل سطر في كل ملف اتغيّر. اقرأه جنب الكود، مش بدل ما تقرأ الكود.

المستندات المكمّلة: `docs/dio-reference.ar.md` (شرح مكتبة Dio بالتفصيل) و
`docs/session-21-dio-newsapi-guide.ar.md` (إزاي استخدمنا Dio في التطبيق ده).
المستند ده بيكمّل من عند النقطة اللي وقفت عندها الجلسة 21 بالظبط.

> ملاحظة: كل أكواد Dart/YAML جوه بلوكات الكود اتسابت زي ما هي بالإنجليزي —
> الكود ميتترجمش. أي اسم متغير أو كلاس أو باراميتر مذكور جوه الشرح العربي
> اتحط بين علامتين (`` ` ``) عشان يفضل واضح ومنفصل عن الجملة العربية.

---

## 1. الصورة الكبيرة

بعد الجلسة 21، التطبيق كان بيكلم الشبكة وبس. اقفل الواي فاي، افتح أي فئة،
هتلاقي شاشة خطأ — حتى لو الفئة دي كنت فاتحها من تلاتين ثانية.

الجلسة دي بتدّي التطبيق **ذاكرة**، وكمان بتنضّف طريقة وصول الكائنات لبعضها.

أربع مواضيع، وكل موضوع ليه ملف واحد هو "الإجابة" بتاعته:

| الموضوع | الملف |
|---|---|
| طبقة البيانات والـ Repository Pattern | `lib/data/repositories/news_repository.dart` |
| مصدر بيانات محلي بـ Hive CE | `lib/data/local/news_local_data_source.dart` |
| الـ Dependency Injection بـ get_it | `lib/core/di/service_locator.dart` |
| الـ Singleton Pattern | `lib/core/di/service_locator.dart` + `lib/core/dio_client.dart` |

تدفق البيانات دلوقتي بقى كده:

```
تضغط على فئة (category)
  -> SourcesViewModel.getSources('general')
       -> NewsRepository.getSources('general')
            -> متخزّن من أقل من ساعة؟          -> رجّعه، من غير أي طلب شبكة
            -> غير كده: NewsApiService         -> GET /v2/top-headlines/sources
                                               -> احفظه في Hive ورجّعه
            -> الطلب فشل؟                      -> رجّع المخزّن مهما كان قِدَمه
            -> فشل والكاش فاضي؟                -> ارمِ ApiException
```

**ولا حاجة فوق الـ Repository اتغيّرت.** الـ ViewModels، الـ Cubits، الـ widgets
— كلهم زي ما هم. **دي بالظبط فايدة الـ Repository Pattern**، وتستاهل تتعرض
قدام الطلبة: نفس الكاش بالظبط شغال في التلات نسخ بتاعة إدارة الحالة للشاشة دي
(`provider` و `cubit` و `cubitSealed`) من غير ما يتغيّر سطر واحد في أي منهم.

---

## 2. طبقة البيانات: مين مسموح له يكلم مين

كلمة "طبقة" (layer) معناها ببساطة قاعدة عن **الاتجاه**. القاعدة عندنا:

```
  Widget            (categories_details_content.dart)
    | بيقرا الحالة وبينادي method واحدة
  State holder      (SourcesViewModel / SourcesCubit / SourcesSealedCubit)
    | بيطلب البيانات
  Repository        (NewsRepository)          <- الكلاس الوحيد اللي بيقرر
    |                        \                   البيانات تيجي منين
  NewsApiService     NewsLocalDataSource
    | dio                    | Hive
  الإنترنت              ذاكرة الموبايل
```

قاعدتين بيخلّوا الكلام ده مفيد:

1. **كل السهام بتشاور لتحت.** الـ Repository عمره ما هيعمل import لـ widget.
   والـ api service مش عارف أصلاً إن فيه كاش موجود.
2. **كل طبقة بتعتمد على *العقد* (contract) بتاع اللي تحتها، مش على الكلاس.**
   `SourcesViewModel` عنده حقل نوعه `NewsRepository` (abstract class)، مش
   `NewsRepositoryImpl` أبداً.

### ليه نتعب نفسنا

الـ Repository في الجلسة 21 كان مجرد ناقل:

```dart
// قبل
Future<List<Source>> getSources(String category) =>
    _newsApiService.getSources(category);
```

كان شكله وساطة من غير لزوم — وفعلاً كان كده، لحد الجلسة دي. لأن الطبقة كانت
موجودة أصلاً، إضافة الكاش لمست **ملف واحد**. ولا ViewModel، ولا Cubit، ولا
widget، ولا أي اختبار فوق الـ Repository احتاج يتغيّر. لو الـ ViewModels كانت
بتنادي `NewsApiService` على طول، الجلسة دي كانت هتبقى إعادة كتابة لستة ملفات
مع ستة مجموعات اختبارات مكسورة.

ودي كل الحجة بتاعة الـ Repository Pattern: تأمين رخيص بتشتريه قبل ما تعرف
هتحتاجه في إيه.

### الـ Repository Pattern في جملة واحدة

> الـ Repository بيدّي التطبيق إجابة واحدة صادقة على سؤال "هاتلي مصادر الفئة
> دي" ويحتفظ بسؤال *"منين؟"* لنفسه تماماً.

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

- **`hive_ce`** — قاعدة البيانات نفسها. Dart خالص، من غير أي اعتماد native.
  حروف "CE" معناها Community Edition: مكتبة `hive` الأصلية وقف تطويرها، و
  `hive_ce` هي الاستكمال. لما تقرا أي درس عن Hive على النت غالباً هيكون عن
  المكتبة القديمة؛ المفاهيم واحدة، أسماء الحزم مختلفة.
- **`hive_ce_flutter`** — بيضيف `Hive.initFlutter()`، اللي عارف فين المسموح
  للتطبيق يكتب ملفات على Android و iOS و Windows وغيرهم. هو اللي بيجيب
  `path_provider` معاه، وعشان كده إحنا **مش** كاتبين `path_provider` بنفسنا.
- **`get_it`** — الـ service locator. مساحة API صغيرة جداً، من غير code
  generation، ومن غير ما تحتاج `BuildContext`.
- **`hive_ce_generator` + `build_runner`** — للتطوير بس. بيقروا الكود بتاعك
  ويكتبوا كلاسات الـ `TypeAdapter` بدالك. مش بيتشحنوا مع التطبيق.

خد بالك من القيد الغريب على `hive_ce_generator`. الإصدار 1.11.3 بيعتمد على
`analyzer ^14`، اللي محتاج `meta ^1.18.3`، لكن `flutter_test` من نسخة Flutter
الحالية مثبّت `meta` على `1.18.0` بالظبط. الـ pub مش هيقدر يرضّي الاتنين، فإحنا
نزّلنا نسخة واحدة. الحاجة دي طبيعية تماماً؛ ورسالة الخطأ من `flutter pub get`
بتقولك الحزمة بالظبط والحل بالظبط.

---

## 4. Hive: هي إيه أصلاً

Hive هي **قاعدة بيانات key-value**. اعتبرها `Map` بتفضل عايشة بعد ما التطبيق
يتقفل.

```dart
box.put('general', someValue);
final value = box.get('general');   // لسه موجودة بعد إعادة التشغيل
```

الحاوية اسمها **box**. كل box هي ملف واحد على الديسك. المفاتيح `String` أو
`int`؛ والقيم أي حاجة Hive عارفة تكتبها.

من غير أي شغل إضافي، Hive عارفة: `int` و `double` و `String` و `bool` و `List`
و `Map` و `DateTime` و `Uint8List`. لكنها **مش** عارفة `Source` دي إيه. عشان
تخزّن واحدة لازم تدّي Hive حاجة اسمها **TypeAdapter**: كائن عارف يحوّل `Source`
لبايتات والعكس.

### 4.1 كتابة الـ adapters باليد — الطريقة القديمة

Hive الكلاسيكية كانت بتخليك تحطّ annotation على كل موديل:

```dart
@HiveType(typeId: 0)
class Source {
  @HiveField(0) String? id;
  @HiveField(1) String? name;
  @HiveField(2) String? description;
  // ... annotation لكل حقل، للأبد
}
```

مشكلتين. الأولى إنها ضوضاء في موديل أصلاً فيه ضوضاء كفاية. والتانية إنها بتشتغل
بس على الكلاسات اللي **إنت** مالكها — مش هتقدر تحطّ annotation على كلاس جاي من
حزمة تانية.

### 4.2 `@GenerateAdapters` — اللي استخدمناه فعلاً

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

قائمة واحدة، في ملف واحد، بتسمّي كل نوع مسموح لـ Hive تخزّنه. الموديلات نفسها
فاضلة نضيفة تماماً — بُصّ على `lib/models/sources_response.dart` وهتلاقي مفيهوش
ولا import واحد لـ Hive.

تلات قواعد مهمة:

- **`Source` لازم تكون في القائمة حتى لو مفيش box بتخزّن `Source` لوحدها.**
  الـ `Article` عندها حقل `Source? source`. والنوع المتداخل محتاج adapter خاص
  بيه. لو سِبتها، التطبيق هيتترجم عادي وبعدين يرمي خطأ وقت التشغيل عند أول
  كتابة: *"Cannot write, unknown type: Source"*. فيه اختبار مخصوص للحالة دي —
  شوف القسم 8.
- **`SourceResponse` و `NewsResponse` مقصود إنهم مش موجودين.** دول مجرد أغلفة
  نقل بتعيش حوالي ملّي ثانيتين بين dio والـ api service. مفيش حاجة بتخزّنهم، وكل
  adapter بياخد رقم نوع (type id) للأبد.
- **`part` — مش `import`.** الملف المتولّد هو *جزء من* الملف ده، وده اللي بيسمح
  للمولّد إنه يضيف كود جوه نفس المكتبة.

### 4.3 اللي `build_runner` طلّعه

```
dart run build_runner build --delete-conflicting-outputs
```

تلات ملفات بيظهروا في `lib/hive/`. **التلاتة بيتعملهم commit في git.**

**`hive_adapters.g.dart`** — الـ adapters. تستاهل تتقرا فعلاً:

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
      ..writeByte(7)        // كام حقل جاي بعد كده
      ..writeByte(0)        // الحقل رقم 0 ...
      ..write(obj.id)       // ... هو الـ id
      ..writeByte(1)
      ..write(obj.name);
      // ...
  }
}
```

خد بالك إن كل حقل بيتكتب كـ **رقم، وبعده القيمة**. مش اسم. عشان كده ملف قاعدة
البيانات بيفضل صغير، وعشان كده كمان فيه فخ واحد حقيقي في Hive — شوف القسم 4.4.

**`hive_registrar.g.dart`** — بيوفّر عليك تسجيل الـ adapters واحد واحد:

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

دي **extension method**، وليها نتيجة عملية واحدة: لو نسيت
`import 'package:news_app_c19/hive/hive_registrar.g.dart';`، النداء
`Hive.registerAdapters()` ببساطة مش هيتعرف، ورسالة الخطأ هتقول *"The method
'registerAdapters' isn't defined for the type 'HiveInterface'"* — ومش هتذكر
الـ import الناقص خالص. احفظ الحتة دي؛ بتضيّع على الناس ساعة.

**`hive_adapters.g.yaml`** — الـ schema:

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

ده ذاكرة إن كل حقل أخد رقم كام. **عمل commit للملف ده مش اختياري.** لو مسحته
وولّدت تاني، الأرقام ممكن تتغيّر، وكل سجل متخزّن على موبايل كل مستخدم هيتفكّ في
الحقول الغلط.

### 4.4 إضافة حقل آمنة. تغيير اسم حقل لأ.

- **إضافة حقل** ← المولّد بيديله أول رقم فاضي. السجلات اللي اتكتبت قبل التغيير
  ببساطة مفيهاش حاجة عند الرقم ده، فبترجع `null`. البيانات القديمة لسه شغالة.
  (لو ضفت حقل **غير nullable**، اديله قيمة افتراضية في الـ constructor، وإلا
  السجلات القديمة هتحاول تحطّ `null` فيه.)
- **تغيير اسم حقل** ← المولّد بيشوف حقل معرفوش قبل كده وحقل اختفى. فبيدّي الاسم
  الجديد رقم جديد. وكل اللي متخزّن تحت الرقم القديم يبقى مش موصول له. عشان تعمل
  rename بجد، عدّل المفتاح في `hive_adapters.g.yaml` بإيدك *قبل* ما تولّد تاني.

في الريبو ده، اللي الموديلات بتتعدّل فيه كل جلسة، دي أكتر حاجة متوقع إنها تكسر.
لو البيانات المخزّنة بدأت ترجع فاضية بعد تعديل موديل، دي أول حاجة تشك فيها.

---

## 5. `lib/data/local/cache_models.dart`

```dart
class CachedSources {
  CachedSources({required this.sources, required this.savedAt});

  final List<Source> sources;
  final DateTime savedAt;
}
```

أي مدخل كاش لازم يفتكر **إمتى** اتكتب، وإلا سؤال "هو ده لسه طازة؟" مش هيبقى ليه
إجابة. كان قدامنا طريقتين.

**الطريقة اللي معملناهاش** — مفتاح تاني جنب الأول:

```dart
_box.put('sources:general', sources);
_box.put('sources:general:_ts', DateTime.now().millisecondsSinceEpoch);
```

وبعدين القراءة بتبقى كده:

```dart
final raw = _box.get('sources:general');        // النوع الثابت: dynamic
if (raw == null) return null;
return (raw as List).cast<Source>();            // الـ cast مسؤوليتك
```

تلات حاجات غلط فيها:

1. **كتابتين ممكن يختلفوا.** لو حصل crash بينهم، هتلاقي ليستة من غير وقت، أو
   وقت من غير ليستة. وكل مكان بيقرا هيحتاج حماية من حالة المفروض إنها مستحيلة.
2. **`dynamic` في كل حتة.** الـ `Box` من غير نوع بترجّع `dynamic`. إنت عارف إن
   العناصر `Source`، لكن الـ analyzer مش عارف. فكل قراءة بتكتب
   `(raw as List).cast<Source>()` بإيدها. (`.cast` كسولة وبترمي الخطأ متأخر عند
   الوصول للعنصر؛ و `List<Source>.from(raw)` بتنسخ حالاً وبترمي الخطأ هنا. ولا
   واحدة فيهم مريحة.)
3. **اتفاقية تسمية المفاتيح هي التوثيق الوحيد.**

**الطريقة اللي عملناها** — حطّ الوقت *جوه* القيمة. ساعتها الـ box تقدر تبقى
مكتوبة بنوع:

```dart
final Box<CachedSources> _sourcesBox;
...
_sourcesBox.get(category)?.sources     // أصلاً List<Source>. من غير cast.
```

كتابة واحدة ذرّية. ونوع Dart حقيقي بدل اتفاقية تسمية. والـ cast معدمش — بس
اتنقل لكود متولّد إنت عمرك ما هتبصّ عليه:

```dart
// من hive_adapters.g.dart
return CachedSources(
  sources: (fields[0] as List).cast<Source>(),   // اتكتبت بدالك
  savedAt: fields[1] as DateTime,
);
```

**والدرس ده أكبر من Hive:** لما تلاقي نفسك بتخلّي حاجتين متزامنين بالاتفاق بس،
دي غالباً حاجة واحدة لابسة قناع.

---

## 6. `lib/data/local/news_local_data_source.dart`

### 6.1 ليه فيه abstract class هنا أصلاً

```dart
abstract class NewsLocalDataSource {
  Future<void> saveSources(String category, List<Source> sources);
  Future<List<Source>?> readSources(String category);
  bool hasFreshSources(String category);
  // ...
}

class HiveNewsLocalDataSource implements NewsLocalDataSource { ... }
```

الـ Repository بيعتمد على الـ abstract class. ده بيجيب حاجتين:

- اختبارات الـ Repository بتستخدم بديل (fake) قايم على `Map` وعمرها ما بتفتح
  قاعدة بيانات. بُصّ على `test/data/repositories/news_repository_test.dart`
  وشوف قصره — دي المكافأة.
- تغيير Hive لـ sqflite بعدين معناه كتابة كلاس واحد جديد. مفيش حاجة فوق الملف
  ده هتلاحظ.

### 6.2 `hasFreshSources` مش `isExpired`

```dart
/// True only when an entry exists **and** is within the TTL.
bool hasFreshSources(String category);
```

شكلها جدل على اسم. لأ مش كده. بُصّ على البديل:

```dart
// لو سمّيناها isExpired، الـ Repository كان هيبقى:
if (!localDataSource.isExpired(category)) {
  // استخدم الكاش
}
```

طيب: `isExpired('فئة-محدش-فتحها-قبل-كده')` المفروض ترجّع إيه؟ مفيش مدخل أصلاً،
يبقى هو مش منتهي الصلاحية — `false`. ومعنى كده إن الكود فوق هيدخل *جوه* فرع
"استخدم الكاش" لكاش فاضي. الكود لسه هيشتغل، لأن السطر اللي بعده هيلاقي `null`
ويكمّل، لكن أي حد بيقرا هيحتاج يفكّر عشان يوصل لده.

بالتسمية الموجبة، حالة الكاش الفاضي بتبقى واضحة صح: مفيش حاجة متخزّنة، يبقى
مفيش حاجة طازة، `false`، روح للشبكة. وفيه اختبار اسمه *"a cold cache does not
short-circuit"* موجود عشان ده بالظبط.

### 6.3 ليه القراءة بتتجاهل الـ TTL

```dart
/// Deliberately ignores the TTL: when the network is down, stale news beats
/// an error screen.
Future<List<Source>?> readSources(String category);
```

"هل هو طازة؟" و"هل هو موجود؟" سؤالين مختلفين، فبقوا methods مختلفة. الـ
Repository بيسأل "طازة؟" وهو بيقرر يتخطّى الشبكة، وبيسأل "فيه أي حاجة أصلاً؟"
بعد ما الشبكة تكون فشلت. لو `readSources` كانت بترجّع `null` للبيانات القديمة،
كان مستحيل نعمل الرجوع للكاش وقت انقطاع النت.

### 6.4 ليه الكتابة بتبلع أخطاءها

```dart
Future<void> saveSources(String category, List<Source> sources) async {
  try {
    await _sourcesBox.put(category, CachedSources(...));
  } on HiveError {
    // Best-effort by contract: see NewsLocalDataSource.
  }
}
```

إحنا لسه جبنا الأخبار بنجاح. لو كتابة **نسخة** منها على الديسك فشلت — الذاكرة
مليانة، الـ box باظت — المستخدم المفروض يشوف أخباره برضه. إن تحويل نداء ناجح
لشاشة خطأ عشان تحسين اختياري فشل ده كلام مش منطقي. ده عقد مقصود، متوثّق على الـ
abstract class، مش `catch` فاضي بالغلط.

### 6.5 مدّتين زمنيتين، مش واحدة

```dart
static const Duration ttl = Duration(hours: 1);        // "أقدر أتخطّى الشبكة؟"
static const Duration retention = Duration(days: 7);   // "هو ده بياخد مساحة وبس؟"
```

دي أدقّ قرار في الملف، ويستاهل الفقرة دي.

`evictExpired()` بتشتغل مرة عند بدء التطبيق عشان الـ boxes ماتكبرش للأبد.
التنفيذ البديهي بيمسح كل حاجة عدّت الـ TTL — وده **غلط**. الرجوع للكاش وقت
انقطاع النت (الفرع 3 في جدول السياسة) شغّال لأنه بيقدّم البيانات المخزّنة
**مهما كان عمرها**. لو التنظيف عند البدء مسح كل حاجة أقدم من ساعة، العرض
بتاع وضع الطيران كان هيشتغل ساعة واحدة بس بعد آخر جلب ناجح، وبعدين يبدأ يورّي
شاشات خطأ من غير ما حد يفهم ليه.

يبقى فيه سؤالين منفصلين بإجابتين منفصلتين:

- **الطزاجة (`ttl`، ساعة)** — بتقرر هل نتخطّى الشبكة. بعدها بنروح نجيب.
- **الاحتفاظ (`retention`، أسبوع)** — بتقرر إمتى المدخل يبقى قديم لدرجة إن محدش
  هيعوزه حتى وهو أوفلاين. بعدها بنفضّي المساحة.

وبين الاتنين، المدخل بيبقى مش صالح للتحميل العادي ولسه قيّم لما الموبايل يبقى
من غير شبكة. وفيه اختبار اسمه *"evictExpired keeps stale-but-usable entries"*
موجود بس عشان يمنع المدّتين دول إنهم يرجعوا يبقوا مدّة واحدة.

وده كمان السبب إن نداء التنظيف في `setupServiceLocator()` ينفع يبقى
fire-and-forget:

```dart
unawaited(getIt<NewsLocalDataSource>().evictExpired());
```

هو بيشتغل بالتوازي مع أول قراءات في أول شاشة. وده كان هيبقى تسابق (race) لو
كان بيمسح على الـ TTL — القراءة ممكن تلاقي المدخل وممكن لأ. لكن المسح على مدة
الاحتفاظ معناه إن المداخل الوحيدة اللي ممكن يمسحها من تحت قراءة هي مداخل محدش
كان هيعوزها أصلاً.

### 6.6 اتنين box، مفتاحهم الـ id اللي معاك أصلاً

```dart
static const String sourcesBoxName = 'sources_cache';   // المفتاح = id الفئة
static const String articlesBoxName = 'articles_cache'; // المفتاح = id المصدر
```

اتنين box بدل box واحدة بمفاتيح مسبوقة ببادئة (`'sources:general'`،
`'articles:bbc-news'`)، لسبب محدد: الـ box اللي بتشيل نوعين قيم مختلفين لازم
تبقى `Box<dynamic>`، وده بيرمي في الزبالة الـ `get` المكتوب بنوع اللي القسم 5
كله كان عنه. اتنين box بأنواع واضحة، مفاتيح بسيطة، ومفيش بادئات نفكّها.

### 6.7 عدم التماثل بين المتزامن وغير المتزامن

```dart
bool hasFreshSources(String category);              // sync
Future<List<Source>?> readSources(String category); // async
```

الاتنين بيوصلوا لنفس الـ box المفتوحة والمتزامنة، يبقى ليه واحدة `Future`؟

عشان كل واحدة بتتسأل لسبب مختلف. `readSources` قراءة بيانات، وقراءة البيانات
هي بالظبط الحاجة اللي تنفيذ مستقبلي ممكن يخلّيها غير متزامنة بجد (ملف، sqflite،
سيرفر). فخلّيها `Future` دلوقتي معناه إن تغيير التنفيذ بعدين مش هيغيّر أي حاجة
فوقها. أما `hasFreshSources` فهي نظرة سريعة على بيانات وصفية، والـ Repository
عايز يتفرّع عليها من غير `await` في نص `if`.

---

## 7. `lib/data/repositories/news_repository.dart`

الجلسة كلها، في method واحدة:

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

### الفروع الأربعة

| الحالة | اللي بيحصل | فيه طلب شبكة؟ |
|---|---|---|
| متخزّن من أقل من ساعة | رجّع الليستة المخزّنة | **لأ** |
| متخزّن، بس أقدم من ساعة | اجلب، احفظ، رجّع الجديد | أيوه |
| الجلب فشل، وفيه حاجة مخزّنة (أي عمر) | رجّع المخزّن | حاول |
| الجلب فشل، ومفيش حاجة مخزّنة | `rethrow` ← شاشة خطأ | حاول |

السياسة دي اسمها **cache-first-with-fallback**. مش هي السياسة العاقلة الوحيدة.
البديل الأساسي، **network-first**، بيشيل الفرع رقم 1: اسأل الـ API دايماً،
واستخدم الكاش بس لما الطلب يفشل. الـ network-first بتوريك بيانات أحدث؛
والـ cache-first أسرع وبتاكل نت أقل. وخد بالك إن مع الـ network-first الصارمة
الـ TTL مكانش هيعمل حاجة خالص في مسار القراءة، وده سبب كويس تشك في أي كود
مكتوب فيه "كاش ساعة واحدة" وهو أصلاً عمره ما بيبصّ على الساعة دي.

### `on ApiException` مش `catch (e)`

```dart
} on ApiException {
```

`NewsApiService` بيلفّ كل فشل بـ `mapApiException`، يبقى `ApiException` فعلاً هي
الحاجة الوحيدة اللي ممكن يرميها. الـ `catch` المجرّد كان هيمسك كمان الأخطاء
بتاعتنا إحنا — زي null dereference في كود التحويل مثلاً — ويقدّم بيانات قديمة
بدل ما ينهار بصوت عالي. امسك الأخطاء اللي إنت متوقّعها؛ وسيب اللي مكنتش
متوقّعها يعدّي.

### اللي اتمسح

```dart
// اتمسح:
static NewsRepository instance = NewsRepositoryImpl(
  NewsApiService(DioClient.instance),
);
```

ده كان **حقل static عام قابل للتعديل** — يعني متغيّر عام (global). أي كود في أي
مكان يقدر يكتب فوقه، وتلاتة من اختباراتنا إحنا كانوا بيعملوا كده بالظبط. القسم
9 بيشرح ليه. واتمسح بدل ما يتعلّم عليه `@Deprecated`: كده الـ analyzer سلّمنا
قائمة الترحيل كاملة على شكل أخطاء ترجمة، تسعة بالظبط.

---

## 8. اختبار طبقة البيانات

### 8.1 `test/data/local/news_local_data_source_test.dart` — قاعدة البيانات الحقيقية الوحيدة

```dart
setUpAll(() async {
  tempDir = Directory.systemTemp.createTempSync('news_app_hive_test');
  Hive.init(tempDir.path);
  Hive.registerAdapters();
  sourcesBox = await Hive.openBox<CachedSources>('test_sources');
  // ...
});
```

أربع حاجات هنا بتعوّر الناس:

- **`Hive.init(path)`، مش `Hive.initFlutter()`.** الـ `initFlutter` بتسأل
  `path_provider` عن مجلد المستندات، و `path_provider` plugin ومالهوش platform
  channel تحت `flutter test`. فبتاخد `MissingPluginException`. في الاختبارات
  إنت بتدّي المسار بنفسك.
- **`registerAdapters()` بتتحطّ في `setUpAll`، مرة واحدة لكل ملف.** النداء
  التاني بيرمي *"There is already a TypeAdapter for typeId"*.
- **`Hive.close()` قبل مسح المجلد المؤقت**، وإلا على Windows المسح بيفشل لأن
  Hive لسه ماسكة الملفات مفتوحة.
- **كل ملف اختبار محتاج مجلد مؤقت خاص بيه.** `flutter test` بيشغّل الملفات
  بالتوازي في isolates؛ وملفين على نفس المسار هيتخانقوا على ملفات القفل.

الاختبار اللي بيستاهل وجوده:

```dart
test('round-trips an article with a nested source', () async {
  await dataSource.saveArticles('bbc-news', [
    Article(title: 'Headline', source: Source(id: 'bbc-news', name: 'BBC News')),
  ]);

  final read = await dataSource.readArticles('bbc-news');

  expect(read!.single.source!.name, 'BBC News');
});
```

امسح `AdapterSpec<Source>()` من `hive_adapters.dart`، ولّد تاني، وده الاختبار
اللي هيقع أحمر. من غيره، الغلطة كانت هتتشحن وتظهر على موبايل مستخدم.

والعمر بيتزوّر بكتابة الغلاف على طول — مش بالنوم أبداً:

```dart
await sourcesBox.put(
  'general',
  CachedSources(
    sources: [Source(id: 'bbc-news')],
    savedAt: DateTime.now().subtract(const Duration(hours: 2)),
  ),
);
```

### 8.2 `test/data/repositories/news_repository_test.dart` — من غير قاعدة بيانات خالص

بديلين (fakes) مكتوبين بالإيد (الريبو ده مش بيستخدم mockito؛ الـ fakes اليدوية
هي أسلوب البيت وبتتقرا أحسن في سياق تعليمي):

```dart
class _FakeNewsApiService implements NewsApiService {
  int sourcesCalls = 0;                        // بيخلّي الاختبار يثبت "متنادتش"
  ApiException? error;

  @override
  Dio get dio => throw UnimplementedError();   // الكلاس الحقيقي بيعرضه؛ محدش هنا بيستخدمه

  @override
  Future<List<Source>> getSources(String category) async {
    sourcesCalls++;
    if (error != null) throw error!;
    return sources;
  }
  // ...
}
```

الـ `sourcesCalls` هو الجزء المهم — بيه بتأكّد **غياب** حاجة:

```dart
test('a fresh cache is served without touching the network', () async {
  local.savedSources['general'] = [Source(id: 'cached')];
  local.freshKeys.add('general');

  final result = await repository.getSources('general');

  expect(result.single.id, 'cached');
  expect(api.sourcesCalls, 0);        // <- الادعاء الحقيقي
});
```

والبديل المحلي بيمسك مجموعة `freshKeys` منفصلة عن الـ `Map` بتاع التخزين، عشان
الاختبار يعرف يعبّر عن حالة **موجود بس قديم** — الحالة اللي بتشغّل الفرعين 2 و
3 من جدول السياسة.

---

## 9. الـ Dependency Injection بـ get_it

### 9.1 المشكلة اللي بيحلّها

`SourcesViewModel` محتاج `NewsRepository`. والـ Repository ده محتاج
`NewsApiService` و `NewsLocalDataSource`. ودول محتاجين `Dio` و اتنين Hive box.
من غير DI، الـ ViewModel هو اللي هيبني ده كله:

```dart
SourcesViewModel()
  : _newsRepository = NewsRepositoryImpl(
      NewsApiService(DioClient.instance),
      HiveNewsLocalDataSource(box1, box2),   // ودول جايين منين أصلاً؟
    );
```

كده الـ ViewModel — كلاس شغلته مؤشرات التحميل — بقى عارف معمارية التطبيق كلها.
غيّر أي constructor تحت وهتعدّل هنا فوق.

**الـ Dependency Injection** هي فكرة إن الكائن المفروض حد **يناوله** اللي محتاجه
بدل ما يبنيه بنفسه. وفيه طريقتين شائعتين للمناولة، والريبو ده بيستخدم
الاتنين، بقصد:

- **Constructor injection** — تمرّره كباراميتر. أوضح شكل: بتشوف كل الاعتماديات
  في التوقيع.
- **Service locator** — سجل عام بتسأله بالنوع. مريح لما حاجة جوّه شجرة الـ
  widgets عميق تكون محتاجة اعتمادية وتمريرها في كل constructor هيبقى مرهق.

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

اقرا التسجيلات كجملة: *"لما حد يطلب `NewsRepository`، ابنِ `NewsRepositoryImpl`
من أي حاجة مسجّلة كـ `NewsApiService` وأي حاجة مسجّلة كـ `NewsLocalDataSource`."*
ومحدش برّه الملف ده بينطق اسم `NewsRepositoryImpl` خالص.

خد بالك من `registerLazySingleton<NewsRepository>` — **الـ type argument هو
الـ abstract class**، والـ *قيمة* هي التنفيذ. وده اللي بيخلّي الاختبار يقدر
يسجّل بديل تحت نفس النوع.

### 9.3 أنواع التسجيل التلاتة

| النداء | إمتى الكائن بيتبني | كام واحد موجود | مستخدم هنا في |
|---|---|---|---|
| `registerSingleton<T>(instance)` | دلوقتي، بإيدك | واحد | الـ box الاتنين |
| `registerLazySingleton<T>(factory)` | عند أول `getIt<T>()` | واحد | dio، api service، data source، repository |
| `registerFactory<T>(factory)` | عند **كل** `getIt<T>()` | واحد جديد كل مرة | ولا حاجة — شوف تحت |

**ليه الـ boxes بتستخدم `registerSingleton` المتلهّف:** `Hive.openBox` غير
متزامنة، والـ factory الكسولة دالة متزامنة عادية. مش هتقدر تعمل `await` جوّاها.
والبدايل (`registerSingletonAsync` + `allReady()`، أو `await _ensureOpen()` في
أول كل method في الـ data source) بيضيفوا ماكينة لتطبيق محتاج الكاش من أول شاشة
أصلاً.

**وليه الباقي كسول:** مش بيكلّف حاجة لحد ما حد يطلب. لو المستخدم عمره ما فتح
فئة، مفيش dio اتبنى أصلاً.

**وليه `registerFactory` مش مستخدمة، والتحذير اللي معاها:**

```dart
//   getIt.registerFactory<NewsCubit>(() => NewsCubit());
//
// registerLazySingleton would be *wrong* for a cubit: every tab would share
// one instance, and the first close() would kill it for all of them.
```

الـ cubits والـ ViewModels هنا بتتعمل من شجرة الـ widgets
(`ChangeNotifierProvider` / `BlocProvider`)، اللي أصلاً بتدّي كل تاب نسخته
وبتتخلّص منها لما التاب يتشال. لو في يوم رجّعت state holder من container، لازم
تبقى `registerFactory`. تسجيل `Cubit` كـ lazy singleton بق كلاسيكي: تفتح تاب،
تقفله، الـ `close()` بتاعه بيشتغل، وفجأة كل التابات التانية عندها cubit ميّت.

### 9.4 السطر الواحد اللي اتغيّر في ستة ملفات

```dart
// قبل
SourcesViewModel({NewsRepository? newsRepository})
  : _newsRepository = newsRepository ?? NewsRepository.instance;

// بعد
SourcesViewModel({NewsRepository? newsRepository})
  : _newsRepository = newsRepository ?? getIt<NewsRepository>();
```

ده constructor injection **و** service locator في نفس الوقت، والـ `??` هو اللي
بيخلّي الجمع ده يشتغل. `getIt<NewsRepository>()` بيتنفّذ **بس** لما الباراميتر
يكون null. يعني:

- التطبيق مش بيمرّر حاجة ← الـ container بيدّي الـ repository المشترك.
- الاختبار بيمرّر بديل ← الـ container محدش لمسه خالص.

والنقطة التانية دي هي السبب إن **ولا اختبار واحد من الستة unit tests احتاج
تعديل** في الجلسة دي. هم أصلاً بيمرّروا بدايل من خلال الـ constructor. اتأكد
بنفسك: اعمل `git show` للـ commit وهتلاقي `sources_view_model_test.dart` مش
فيه.

### 9.5 اختبارات الـ widgets التلاتة

دول مكانش ينفع يستخدموا constructor injection، لأن اللي بيتختبر widget بيبني
الـ ViewModel بتاعه جوّاه. قبل كده كانوا بيمدّوا إيدهم للمتغيّر العام:

```dart
// قبل
setUp(() {
  realRepository = NewsRepository.instance;   // خزّن الحقيقي
  fake = _FakeNewsRepository();
  NewsRepository.instance = fake;             // اكتب فوق العام
});
tearDown(() => NewsRepository.instance = realRepository);   // رجّعه
```

بعد كده:

```dart
setUp(() async {
  await getIt.reset();
  fake = _FakeNewsRepository();
  getIt.registerSingleton<NewsRepository>(fake);
});
tearDown(() async => getIt.reset());
```

رقصة "خزّن ورجّع" راحت، لأن مفيش حاجة ترجّعها: الاختبارات عمرها ما بتنادي
`setupServiceLocator()`، يبقى مفيش repository حقيقي اتسجّل أصلاً. و`reset()`
بترجّع `Future` ولازم تعملها `await`.

وحاجة كمان تستاهل الملاحظة: **الاختبارات دي مش بتفتح قاعدة بيانات.** مع
repository بديل مسجّل، الـ `NewsRepositoryImpl` و `HiveNewsLocalDataSource`
والـ box الاتنين عمرهم ما اتبنوا. الطبقات هي اللي بتخلّي ده ممكن.

خاصيتين في get_it هتشوفهم في كودات تانية:

- **`getIt.allowReassignment = true`** بتخليك تسجّل تاني من غير reset. مريحة،
  بس بتخبّي كمان أخطاء تسجيل مزدوج حقيقية. إحنا بنفضّل الـ reset الصريح.
- **`pushNewScope()` / `popScope()`** بتحجب رسم بياني موجود بدل ما تستبدله —
  الأداة الصح لما يكون **فيه** رسم أساسي وإنت عايز تغيّر حاجة واحدة (اختبار
  تكامل بينادي `setupServiceLocator()` الحقيقية ويستبدل الـ api service بس).
  هنا مفيش رسم أساسي، يبقى `reset()` هي الإجابة الأبسط والصح.

---

## 10. الـ Singleton Pattern

الـ **singleton** هو كلاس ليه نسخة واحدة بالظبط طول عمر التطبيق. مفيد لما
الحاجة تكون غالية (HTTP client بـ connection pools) أو لازم تتشارك (مقبض قاعدة
بيانات).

الريبو دلوقتي فيه أربع طرق مختلفة للحصول على واحد، ومقارنتهم هي الدرس الحقيقي.

### 10.1 يدوي، كسول — `lib/core/dio_client.dart`

```dart
class DioClient {
  static Dio? _dio;
  static Dio get instance => _dio ??= _getDio();
  static Dio _getDio() { /* base options, interceptors */ }
}
```

- `_dio` خاص (private)، و `instance` **getter من غير setter** — مفيش حاجة برّه
  تقدر تستبدله.
- `??=` معناها "حطّ القيمة بس لو null"، يعني الـ `Dio` بيتبني عند أول استخدام
  وبيتعاد استخدامه للأبد.

ده singleton مشروع، والجلسة دي **سابته**.

### 10.2 يدوي، متلهّف، قابل للتعديل — اللي مسحناه

```dart
static NewsRepository instance = NewsRepositoryImpl(...);   // اتمسح
```

شكله شبه اللي فوق، لكنه مختلف جداً في الحقيقة:

| | `DioClient.instance` | `NewsRepository.instance` |
|---|---|---|
| getter ولا حقل | getter بس — مش هيتغيّر | **حقل عام قابل للتعديل** — أي حد يكتب فوقه |
| كسول | أيوه | لأ: بيتبني وقت تحميل الكلاس، حتى في اختبارات عمرها ما استخدمته |
| قابل للاستبدال في الاختبارات | لأ (ومحتاجناش) | أيوه — تلات اختبارات عملوا كده بالظبط |
| الوصف الأمين | singleton كسول | متغيّر عام لابس بدلة |

القابلية للتعديل هي العلامة الفارقة. الـ "singleton" اللي أي كود يقدر يعيد
تعيينه في أي لحظة مش بيفرض نسخة واحدة فعلاً — هو بيفرض **اسم** واحد. وحقيقة إن
اختباراتنا اضطرت تخزّنه وتكتب فوقه وترجّعه هي بالظبط الوجع اللي الـ DI موجود
عشان يشيله.

### 10.3 singleton بيديره الـ container

```dart
getIt.registerLazySingleton<NewsRepository>(() => NewsRepositoryImpl(...));
```

نفس ضمانة العمر بتاعة 10.1، بتلات فروق مهمة:

- أماكن النداء بتطلب **نوع**، مش اسم كلاس، فمش بتعتمد على التنفيذ.
- استبداله في اختبار سطر واحد، من غير متغيّر عام قابل للتعديل.
- وصفة البناء في ملف واحد بدل ما تكون متبعترة.

### 10.4 singleton متلهّف بيديره الـ container

```dart
getIt.registerSingleton<Box<CachedSources>>(sourcesBox);
```

بيتستخدم لما الكائن ميقدرش يتبني بكسل — هنا لأن `openBox` غير متزامنة.

### 10.5 يبقى أستخدم إيه؟

فضّل 10.3. وسيب 10.1 لما تكون فعلاً مكتفية بنفسها ومحدش محتاج يستبدلها —
`DioClient` هي كده بالظبط، وسيبناها مكانها كمقارنة مقصودة، ملفوفة بالـ
container:

```dart
getIt.registerLazySingleton<Dio>(() => DioClient.instance);
```

السطر ده يستاهل تبصّ عليه شوية: get_it **مش** بتمنع الـ singleton اليدوي. هي
بتدّي أماكن النداء نوع تطلبه بدل اسم كلاس تمدّ إيدها عليه.

وابعد عن 10.2 خالص. لو لقيت نفسك بتكتب static عام قابل للتعديل عشان الاختبارات
تقدر تبدّله، دي اللحظة اللي تجيب فيها container.

**تمرين إضافي:** خلّي `DioClient._getDio()` عامة باسم `DioClient.buildDio()`
وسجّل `getIt.registerLazySingleton<Dio>(DioClient.buildDio)`، وامسح الحقل الـ
static. ساعتها الـ container هيبقى آلية الـ singleton الوحيدة في التطبيق.

---

## 11. `lib/main.dart` — الترتيب مهم

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  Hive.registerAdapters();

  await setupServiceLocator();

  runApp(const MyApp());
}
```

أربع خطوات، وولا واحدة فيهم ينفع تتحرّك:

1. **`WidgetsFlutterBinding.ensureInitialized()`** — الـ `initFlutter` بتمدّ
   إيدها لـ `path_provider`، وده plugin، والـ plugins محتاجة الـ binding. لو
   سِبتها هتاخد *"Binding has not yet been initialized"*.
2. **`Hive.initFlutter('news_app_c19')`** — بتقرر ملفات قاعدة البيانات هتعيش
   فين. على Android ده جوّه مجلد مستندات التطبيق نفسه؛ وعلى الويب ده IndexedDB
   والمسار بيتجاهل. والباراميتر ده اسم مجلد فرعي، ومش زينة: على Windows و macOS
   الـ "documents directory" هو مجلد Documents بتاع **المستخدم** نفسه، يعني
   نداء `initFlutter()` من غير باراميتر بيرمي `sources_cache.hive` و
   `articles_cache.hive` جوّاه على طول. مرّر مجلد فرعي دايماً.
3. **`Hive.registerAdapters()`** — بتعرّف Hive على الأربع أنواع بتوعنا. لازم
   تيجي قبل أي `openBox` لـ box بنوع؛ الـ box مش هتقدر تفكّ حاجة Hive مش عارفة
   تحلّلها.
4. **`setupServiceLocator()`** — بتفتح الـ boxes وبتبني الرسم البياني.

خد بالك من التقسيم: `main` بتتعامل مع أسئلة **المنصة** (الـ bindings، الملفات
بتروح فين)، و `setupServiceLocator` بتتعامل مع أسئلة **الرسم البياني** (مين
بيعتمد على مين). وعشان كده ملف الـ service locator مفيهوش نداء `initFlutter`
وبيفضل صالح للاستخدام من اختبار.

و `main` بقت `Future<void> main() async` بسبب الـ awaits. ده طبيعي ومطلوب.

### لو التطبيق فتح على شاشة سودة

أي استثناء بيتّرمي جوه `setupServiceLocator()` بيحصل **قبل** `runApp`، يعني
مفيش شجرة widgets تعرض الخطأ فيها — هتاخد شاشة سودة و stack trace في الـ
console. السبب المعتاد هو عدم توافق schema بعد تعديل موديل (شوف 4.4). ومخرج
الطوارئ للطالب هو إنه يشيل التطبيق، وده بيمسح الـ boxes.

---

## 12. اللي تعرضه عملي قدام الطلبة

اعمل ده على Windows أو Android أو iOS. **مش Chrome** — المتصفح عنده كاش
وسلوك IndexedDB خاص بيه، وده بيبوّظ وضوح العرض.

1. **متصل بالنت، افتح فئة.** الـ PrettyDioLogger هيطبع طلب
   `top-headlines/sources`. والتابات هتظهر.
2. **اعمل hot restart وافتح نفس الفئة.** *مفيش أي طلب شبكة في الـ console*،
   والتابات ظهرت برضه. ده الفرع رقم 1 من جدول السياسة — الكاش أقل من ساعة،
   فالتطبيق أصلاً مسألش.
3. **اقفل التطبيق، شغّل وضع الطيران، افتحه تاني، نفس الفئة.** كل حاجة لسه
   بتظهر. ده الفرع رقم 3، وده العرض اللي الجلسة كلها موجودة عشانه. وبيشتغل
   مهما كان الجلب بقاله قد إيه — جرّبه بكرة — لأن التنظيف بيمسح على مدة
   الاحتفاظ (أسبوع) مش على الـ TTL بتاع الطزاجة (ساعة). شوف 6.5.
4. **وضع الطيران، افتح فئة عمرك ما فتحتها.** شاشة الخطأ وزرار "Try again"
   شغال. الفرع رقم 4 — مفيش حاجة تتعرض فعلاً.
5. **غيّر `kApproach` في `lib/ui/screens/home_screen.dart`** لـ `cubit` وبعدين
   `cubitSealed`، وكرّر الخطوات من 2 لـ 4. السلوك واحد في كل مرة، لأن ولا ملف
   من دول عارف إن فيه كاش أصلاً. دي خلاصة موضوع الـ Repository Pattern.
6. **اختياري:** افتح Hive CE Inspector في Flutter DevTools وبُصّ جوّه
   `sources_cache` و `articles_cache`.

---

## 13. الملفات اللي اتغيّرت في الجلسة دي

**جديد:**

| الملف | هو إيه |
|---|---|
| `lib/data/local/cache_models.dart` | `CachedSources` / `CachedArticles` — البيانات + الوقت |
| `lib/data/local/news_local_data_source.dart` | عقد الكاش وتنفيذه بـ Hive |
| `lib/hive/hive_adapters.dart` | قائمة `@GenerateAdapters` |
| `lib/hive/hive_adapters.g.dart` | adapters متولّدة (بيتعملها commit) |
| `lib/hive/hive_registrar.g.dart` | `Hive.registerAdapters()` متولّدة (بيتعملها commit) |
| `lib/hive/hive_adapters.g.yaml` | schema متولّدة — **لازم** يتعملها commit |
| `lib/core/di/service_locator.dart` | `getIt` و `setupServiceLocator()` |
| `test/data/local/news_local_data_source_test.dart` | 11 اختبار، Hive حقيقية على مجلد مؤقت |
| `test/data/repositories/news_repository_test.dart` | 12 اختبار، سياسة الكاش، من غير Hive |

**اتغيّر:**

| الملف | التغيير |
|---|---|
| `pubspec.yaml` | +hive_ce و hive_ce_flutter و get_it و hive_ce_generator و build_runner |
| `lib/main.dart` | main غير متزامنة: bindings ← Hive ← adapters ← service locator |
| `lib/data/repositories/news_repository.dart` | بياخد local data source؛ سياسة الكاش؛ مسح `static instance` |
| الستة state holders | سطر واحد لكل واحد: `NewsRepository.instance` ← `getIt<NewsRepository>()` |
| الـ 3 widget tests | استبدال الـ static ← `getIt.reset()` + `registerSingleton` |
| `.gitignore` | وقفنا تجاهل `docs/` |

**متغيّرش، ويستاهل الملاحظة:** كل الموديلات، وكل الـ widgets، والـ **unit tests**
الستة بتوع الـ state holders. تغيير في مصدر البيانات المفروض ميوصلش للواجهة،
وفعلاً موصلش.

---

## 14. تمارين

1. **اكسر الـ adapter المتداخل.** امسح `AdapterSpec<Source>()` من
   `hive_adapters.dart`، ولّد تاني، وشغّل الاختبارات. اقرا رسالة الفشل. رجّعها.
2. **غيّر اسم حقل.** غيّر `Source.name` لـ `Source.title`، ولّد تاني، وشوف
   البيانات المخزّنة بترجع null. وبعدين صلّحها صح بتعديل المفتاح في
   `hive_adapters.g.yaml` قبل التوليد.
3. **حوّل لـ network-first.** امسح فرع الكاش الطازة من
   `NewsRepositoryImpl.getSources`. أنهي اختبارات هتقع؟ هل هم اللي كنت متوقعهم؟
4. **غيّر الـ TTL لعشر ثواني** وكرّر الخطوة 2 من العرض العملي.
5. **ضيف `forceRefresh`.** ضيف باراميتر `bool forceRefresh = false` لـ
   `NewsRepository.getSources` ووصّله بـ pull-to-refresh. لاحظ كام fake
   repository في `test/` هيضطر يتغيّر — دي التكلفة الحقيقية لتغيير interface،
   وحجة كويسة إنك تظبطه بدري.
6. **كمّل تنضيف الـ singleton.** اعمل التمرين الإضافي في 10.5 وخلّي الـ
   container هو آلية الـ singleton الوحيدة في التطبيق.
