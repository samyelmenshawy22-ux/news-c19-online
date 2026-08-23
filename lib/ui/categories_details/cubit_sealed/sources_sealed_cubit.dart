import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// Step 3: the state stops being "three fields that may disagree" and becomes
/// one of four cases.
///
/// With the flat state you could build `isLoading: true` together with an
/// `errorMessage` - a combination that means nothing. Here that state cannot be
/// written down at all, and the View's `switch` has to handle every case, so a
/// forgotten branch is a compile error instead of a blank screen.
sealed class SourcesSealedState {
  const SourcesSealedState();
}

/// Before anything was asked for.
class SourcesInitial extends SourcesSealedState {
  const SourcesInitial();
}

class SourcesLoading extends SourcesSealedState {
  const SourcesLoading();
}

class SourcesSuccess extends SourcesSealedState {
  final List<Source> sources;

  const SourcesSuccess(this.sources);
}

class SourcesError extends SourcesSealedState {
  final String message;

  const SourcesError(this.message);
}

/// Same repository, same error handling as [SourcesCubit]. Only the shape of
/// what it emits changed: a whole new state instead of a copy of the old one.
class SourcesSealedCubit extends Cubit<SourcesSealedState> {
  final NewsRepository _newsRepository;

  /// Pass a fake repository in tests; the app passes nothing and the service
  /// locator supplies the shared one.
  SourcesSealedCubit({NewsRepository? newsRepository})
    : _newsRepository = newsRepository ?? getIt<NewsRepository>(),
      super(const SourcesInitial());

  Future<void> getSources(String categoryId) async {
    emit(const SourcesLoading());

    try {
      emit(SourcesSuccess(await _newsRepository.getSources(categoryId)));
    } on ApiException catch (e) {
      emit(SourcesError(e.message));
    }
  }
}
