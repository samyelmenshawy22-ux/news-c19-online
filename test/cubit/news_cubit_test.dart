import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/cubit/news_cubit.dart';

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
  test('success fills articles and stops loading', () async {
    final cubit = NewsCubit(
      newsRepository: _FakeNewsRepository(
        result: [Article(title: 'Flutter 4 is out')],
      ),
    );

    await cubit.getNews('bbc-news');

    expect(cubit.state.isLoading, false);
    expect(cubit.state.errorMessage, isNull);
    expect(cubit.state.articles.single.title, 'Flutter 4 is out');
  });

  test('ApiException fills errorMessage and clears articles', () async {
    final cubit = NewsCubit(
      newsRepository: _FakeNewsRepository(
        error: const ApiException(
          'No internet connection. Please check your network.',
        ),
      ),
    );

    await cubit.getNews('bbc-news');

    expect(cubit.state.isLoading, false);
    expect(
      cubit.state.errorMessage,
      'No internet connection. Please check your network.',
    );
    expect(cubit.state.articles, isEmpty);
  });

  test('retry after an error clears the old message', () async {
    final failing = NewsCubit(
      newsRepository: _FakeNewsRepository(error: const ApiException('boom')),
    );
    await failing.getNews('bbc-news');
    expect(failing.state.errorMessage, 'boom');

    final succeeding = NewsCubit(
      newsRepository: _FakeNewsRepository(result: [Article(title: 'ok')]),
    );
    await succeeding.getNews('bbc-news');
    expect(succeeding.state.errorMessage, isNull);
  });
}
