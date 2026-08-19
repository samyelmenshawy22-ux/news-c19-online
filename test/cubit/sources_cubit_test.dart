import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/cubit/sources_cubit.dart';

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

/// The same three tests as `sources_view_model_test.dart`. The only change is
/// where the values are read from: `cubit.state` instead of the view model.
void main() {
  test('success fills sources and stops loading', () async {
    final cubit = SourcesCubit(
      newsRepository: _FakeNewsRepository(
        result: [Source(id: 'bbc-news', name: 'BBC News')],
      ),
    );

    await cubit.getSources('general');

    expect(cubit.state.isLoading, false);
    expect(cubit.state.errorMessage, isNull);
    expect(cubit.state.sources.single.id, 'bbc-news');
  });

  test('ApiException fills errorMessage and clears sources', () async {
    final cubit = SourcesCubit(
      newsRepository: _FakeNewsRepository(
        error: const ApiException('Your API key is invalid.'),
      ),
    );

    await cubit.getSources('general');

    expect(cubit.state.isLoading, false);
    expect(cubit.state.errorMessage, 'Your API key is invalid.');
    expect(cubit.state.sources, isEmpty);
  });

  test('emits when loading starts and when it finishes', () async {
    final cubit = SourcesCubit(newsRepository: _FakeNewsRepository(result: []));
    var emissions = 0;
    cubit.stream.listen((_) => emissions++);

    await cubit.getSources('general');
    // The stream is async, so let the two events land before counting.
    await Future.delayed(Duration.zero);

    expect(emissions, 2);
  });
}
