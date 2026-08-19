import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/sources_view_model.dart';

/// Stands in for the real repository. No network, no dio call.
class _FakeNewsRepository implements NewsRepository {
  final List<Source>? result;
  final ApiException? error;

  _FakeNewsRepository({this.result, this.error});

  @override
  Future<List<Source>> getSources(String category) async {
    if (error != null) throw error!;
    return result!;
  }

  @override
  Future<List<Article>> getNews(String sourceId) async => [];
}

void main() {
  test('success fills sources and stops loading', () async {
    final viewModel = SourcesViewModel(
      newsRepository: _FakeNewsRepository(
        result: [Source(id: 'bbc-news', name: 'BBC News')],
      ),
    );

    await viewModel.getSources('general');

    expect(viewModel.isLoading, false);
    expect(viewModel.errorMessage, isNull);
    expect(viewModel.sources.single.id, 'bbc-news');
  });

  test('ApiException fills errorMessage and clears sources', () async {
    final viewModel = SourcesViewModel(
      newsRepository: _FakeNewsRepository(
        error: const ApiException('Your API key is invalid.'),
      ),
    );

    await viewModel.getSources('general');

    expect(viewModel.isLoading, false);
    expect(viewModel.errorMessage, 'Your API key is invalid.');
    expect(viewModel.sources, isEmpty);
  });

  test('notifies listeners when loading starts and when it finishes', () async {
    final viewModel = SourcesViewModel(
      newsRepository: _FakeNewsRepository(result: []),
    );
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    await viewModel.getSources('general');

    expect(notifications, 2);
  });
}
