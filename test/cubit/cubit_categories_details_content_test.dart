import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/cubit/categories_details_content.dart';

/// Registered in [getIt] so the widget tree runs against it instead of the
/// network. `error` is mutable so a retry can succeed.
class _FakeNewsRepository implements NewsRepository {
  List<Source> sources = [];
  ApiException? error;

  /// Every source id the tabs asked for, in order. Proves the tabs do not
  /// share one cubit.
  final List<String> newsCalls = [];

  @override
  Future<List<Source>> getSources(String category) async {
    if (error != null) throw error!;
    return sources;
  }

  @override
  Future<List<Article>> getNews(String sourceId) async {
    newsCalls.add(sourceId);
    return [];
  }
}

/// The Provider version of these tests lives in
/// `test/categories_details_content_test.dart`. Same expectations, same fake:
/// the screen behaves identically no matter which state layer drives it.
void main() {
  late _FakeNewsRepository fake;

  setUp(() async {
    // No "save the real one and put it back" dance: tests never call
    // setupServiceLocator(), so nothing registered a real repository and there
    // is nothing to restore. reset() returns a Future and must be awaited.
    await getIt.reset();
    fake = _FakeNewsRepository();
    getIt.registerSingleton<NewsRepository>(fake);
  });

  tearDown(() async => getIt.reset());

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CubitCategoriesDetailsContent(
          categoryModel: CategoryModel.categories.first,
        ),
      ),
    );
  }

  testWidgets('shows a spinner while the sources are loading', (tester) async {
    await pumpScreen(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump();
  });

  testWidgets('shows the error message and retries when asked', (tester) async {
    fake.error = const ApiException('Your API key is invalid.');

    await pumpScreen(tester);
    await tester.pump();

    expect(find.text('Your API key is invalid.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    // Retry against a service that now works.
    fake.error = null;
    fake.sources = [Source(id: 'bbc-news', name: 'BBC News')];
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Your API key is invalid.'), findsNothing);
    expect(find.text('BBC News'), findsOneWidget);
  });

  testWidgets('shows an empty state instead of a broken TabBar', (
    tester,
  ) async {
    fake.sources = [];

    await pumpScreen(tester);
    await tester.pump();

    expect(find.text('No sources for this category'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets('builds one tab per source', (tester) async {
    fake.sources = [
      Source(id: 'bbc-news', name: 'BBC News'),
      Source(id: 'cnn', name: 'CNN'),
    ];

    await pumpScreen(tester);
    await tester.pump();

    expect(find.byType(TabBar), findsOneWidget);
    expect(find.text('BBC News'), findsOneWidget);
    expect(find.text('CNN'), findsOneWidget);
  });

  testWidgets('every tab has its own cubit and loads its own source', (
    tester,
  ) async {
    fake.sources = [
      Source(id: 'bbc-news', name: 'BBC News'),
      Source(id: 'cnn', name: 'CNN'),
    ];

    await pumpScreen(tester);
    await tester.pump();
    await tester.pump();

    // Only the visible tab fetched so far.
    expect(fake.newsCalls, ['bbc-news']);

    await tester.tap(find.text('CNN'));
    // Not pumpAndSettle: the spinner animates forever and would never settle.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // A second, separate cubit fetched CNN. One shared cubit would have
    // refetched 'bbc-news' or nothing at all.
    expect(fake.newsCalls, ['bbc-news', 'cnn']);
  });
}
