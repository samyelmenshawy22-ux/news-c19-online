import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/cubit_sealed/news_sealed_cubit.dart';

/// Stands in for the real repository. No network, no dio call.
class _FakeNewsRepository implements NewsRepository {
  final List<Article>? result;
  final ApiException? error;

  _FakeNewsRepository({this.result, this.error});

  @override
  Future<List<Article>> getNews(String sourceId) async {
    if (error != null) throw error!;
    return result!;
  }

  @override
  Future<List<Source>> getSources(String category) async => [];
}

void main() {
  test('success ends in NewsSuccess', () async {
    final cubit = NewsSealedCubit(
      newsRepository: _FakeNewsRepository(
        result: [Article(title: 'Flutter 4 is out')],
      ),
    );

    await cubit.getNews('bbc-news');

    final state = cubit.state;
    expect(state, isA<NewsSuccess>());
    expect((state as NewsSuccess).articles.single.title, 'Flutter 4 is out');
  });

  test('ApiException ends in NewsError carrying the message', () async {
    final cubit = NewsSealedCubit(
      newsRepository: _FakeNewsRepository(
        error: const ApiException(
          'No internet connection. Please check your network.',
        ),
      ),
    );

    await cubit.getNews('bbc-news');

    final state = cubit.state;
    expect(state, isA<NewsError>());
    expect(
      (state as NewsError).message,
      'No internet connection. Please check your network.',
    );
  });

  test('retry after an error leaves no error state behind', () async {
    final failing = NewsSealedCubit(
      newsRepository: _FakeNewsRepository(error: const ApiException('boom')),
    );
    await failing.getNews('bbc-news');
    expect(failing.state, isA<NewsError>());

    final succeeding = NewsSealedCubit(
      newsRepository: _FakeNewsRepository(result: [Article(title: 'ok')]),
    );
    await succeeding.getNews('bbc-news');
    expect(succeeding.state, isA<NewsSuccess>());
  });
}
