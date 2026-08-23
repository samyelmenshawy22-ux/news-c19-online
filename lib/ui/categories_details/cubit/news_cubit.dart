import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';

/// State of one source's articles list. See [SourcesState] for why there is no
/// Equatable here.
class NewsState {
  final bool isLoading;
  final String? errorMessage;
  final List<Article> articles;

  const NewsState({
    this.isLoading = false,
    this.errorMessage,
    this.articles = const [],
  });

  NewsState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    List<Article>? articles,
  }) {
    return NewsState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      articles: articles ?? this.articles,
    );
  }
}

/// Same job as `NewsViewModel`, with `emit` instead of `notifyListeners`.
///
/// Every tab creates its own instance, so tabs never overwrite each other.
class NewsCubit extends Cubit<NewsState> {
  final NewsRepository _newsRepository;

  /// Pass a fake repository in tests; the app passes nothing and the service
  /// locator supplies the shared one.
  NewsCubit({NewsRepository? newsRepository})
    : _newsRepository = newsRepository ?? getIt<NewsRepository>(),
      super(const NewsState());

  Future<void> getNews(String sourceId) async {
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      final articles = await _newsRepository.getNews(sourceId);
      emit(state.copyWith(isLoading: false, articles: articles));
    } on ApiException catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: e.message,
          articles: const [],
        ),
      );
    }
  }
}
