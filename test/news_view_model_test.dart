import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/news_view_model.dart';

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
    final viewModel = NewsViewModel(
      newsRepository: _FakeNewsRepository(
        result: [Article(title: 'Flutter 4 is out')],
      ),
    );

    await viewModel.getNews('bbc-news');

    expect(viewModel.isLoading, false);
    expect(viewModel.errorMessage, isNull);
    expect(viewModel.articles.single.title, 'Flutter 4 is out');
  });

  test('ApiException fills errorMessage and clears articles', () async {
    final viewModel = NewsViewModel(
      newsRepository: _FakeNewsRepository(
        error: const ApiException(
          'No internet connection. Please check your network.',
        ),
      ),
    );

    await viewModel.getNews('bbc-news');

    expect(viewModel.isLoading, false);
    expect(
      viewModel.errorMessage,
      'No internet connection. Please check your network.',
    );
    expect(viewModel.articles, isEmpty);
  });

  test('retry after an error clears the old message', () async {
    final failing = NewsViewModel(
      newsRepository: _FakeNewsRepository(error: const ApiException('boom')),
    );
    await failing.getNews('bbc-news');
    expect(failing.errorMessage, 'boom');

    final succeeding = NewsViewModel(
      newsRepository: _FakeNewsRepository(result: [Article(title: 'ok')]),
    );
    await succeeding.getNews('bbc-news');
    expect(succeeding.errorMessage, isNull);
  });
}
