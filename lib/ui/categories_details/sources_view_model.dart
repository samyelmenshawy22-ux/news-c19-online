import 'package:flutter/material.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// Holds the state of the sources tabs: loading, error, or the sources list.
///
/// The View only reads these three fields and calls [getSources]. It knows
/// nothing about dio, http or json.
class SourcesViewModel extends ChangeNotifier {
  final NewsRepository _newsRepository;

  /// Pass a fake repository in tests; the app passes nothing and the service
  /// locator supplies the shared one.
  SourcesViewModel({NewsRepository? newsRepository})
    : _newsRepository = newsRepository ?? getIt<NewsRepository>();

  bool isLoading = false;
  String? errorMessage;
  List<Source> sources = [];

  Future<void> getSources(String categoryId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      sources = await _newsRepository.getSources(categoryId);
    } on ApiException catch (e) {
      errorMessage = e.message;
      sources = [];
    }

    isLoading = false;
    notifyListeners();
  }
}
