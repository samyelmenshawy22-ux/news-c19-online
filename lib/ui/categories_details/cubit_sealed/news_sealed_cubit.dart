import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';

/// One source's articles, as four cases instead of three fields.
sealed class NewsSealedState {
  const NewsSealedState();
}

class NewsInitial extends NewsSealedState {
  const NewsInitial();
}

class NewsLoading extends NewsSealedState {
  const NewsLoading();
}

class NewsSuccess extends NewsSealedState {
  final List<Article> articles;

  const NewsSuccess(this.articles);
}

class NewsError extends NewsSealedState {
  final String message;

  const NewsError(this.message);
}

/// Every tab creates its own instance, so tabs never overwrite each other.
class NewsSealedCubit extends Cubit<NewsSealedState> {
  final NewsRepository _newsRepository;

  /// Pass a fake repository in tests; the app passes nothing and the service
  /// locator supplies the shared one.
  NewsSealedCubit({NewsRepository? newsRepository})
    : _newsRepository = newsRepository ?? getIt<NewsRepository>(),
      super(const NewsInitial());

  Future<void> getNews(String sourceId) async {
    emit(const NewsLoading());

    try {
      emit(NewsSuccess(await _newsRepository.getNews(sourceId)));
    } on ApiException catch (e) {
      emit(NewsError(e.message));
    }
  }
}
