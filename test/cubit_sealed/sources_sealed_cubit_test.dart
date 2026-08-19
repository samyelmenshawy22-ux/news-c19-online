import 'package:flutter_test/flutter_test.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/cubit_sealed/sources_sealed_cubit.dart';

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

/// Same three tests again. With sealed states the assertion is about *which*
/// state came out, not about a combination of fields.
void main() {
  test('success ends in SourcesSuccess', () async {
    final cubit = SourcesSealedCubit(
      newsRepository: _FakeNewsRepository(
        result: [Source(id: 'bbc-news', name: 'BBC News')],
      ),
    );

    await cubit.getSources('general');

    final state = cubit.state;
    expect(state, isA<SourcesSuccess>());
    expect((state as SourcesSuccess).sources.single.id, 'bbc-news');
  });

  test('ApiException ends in SourcesError carrying the message', () async {
    final cubit = SourcesSealedCubit(
      newsRepository: _FakeNewsRepository(
        error: const ApiException('Your API key is invalid.'),
      ),
    );

    await cubit.getSources('general');

    final state = cubit.state;
    expect(state, isA<SourcesError>());
    expect((state as SourcesError).message, 'Your API key is invalid.');
  });

  test('emits Loading then Success, starting from Initial', () async {
    final cubit = SourcesSealedCubit(
      newsRepository: _FakeNewsRepository(result: []),
    );
    expect(cubit.state, isA<SourcesInitial>());

    final emitted = <SourcesSealedState>[];
    cubit.stream.listen(emitted.add);

    await cubit.getSources('general');
    // The stream is async, so let the two events land before checking.
    await Future.delayed(Duration.zero);

    expect(emitted, [isA<SourcesLoading>(), isA<SourcesSuccess>()]);
  });
}
