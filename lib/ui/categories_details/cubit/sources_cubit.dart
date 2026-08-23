import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// The same three fields the ViewModel held, moved into one immutable object.
///
/// No Equatable on purpose: `emit` drops a state that is `==` to the current
/// one, so a value-equal state would be swallowed silently. A plain class means
/// every `copyWith` is a new instance and every `emit` reaches the View, exactly
/// like `notifyListeners()` did.
class SourcesState {
  final bool isLoading;
  final String? errorMessage;
  final List<Source> sources;

  const SourcesState({
    this.isLoading = false,
    this.errorMessage,
    this.sources = const [],
  });

  /// `clearError: true` is needed because `errorMessage: null` cannot tell
  /// "leave it as it is" apart from "wipe it".
  SourcesState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    List<Source>? sources,
  }) {
    return SourcesState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      sources: sources ?? this.sources,
    );
  }
}

/// Same job as `SourcesViewModel`, same repository, same error handling.
///
/// The only thing that changed: the fields live in [SourcesState] and
/// `notifyListeners()` became `emit(...)`.
class SourcesCubit extends Cubit<SourcesState> {
  final NewsRepository _newsRepository;

  /// Pass a fake repository in tests; the app passes nothing and the service
  /// locator supplies the shared one.
  SourcesCubit({NewsRepository? newsRepository})
    : _newsRepository = newsRepository ?? getIt<NewsRepository>(),
      super(const SourcesState());

  Future<void> getSources(String categoryId) async {
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      final sources = await _newsRepository.getSources(categoryId);
      emit(state.copyWith(isLoading: false, sources: sources));
    } on ApiException catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: e.message,
          sources: const [],
        ),
      );
    }
  }
}
