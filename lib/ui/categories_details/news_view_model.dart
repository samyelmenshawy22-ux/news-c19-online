import 'package:flutter/material.dart';
import 'package:news_app_c19/core/api_exception.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/models/news_response.dart';

/// Holds the state of one source's articles list.
///
/// Every tab creates its own instance, so tabs never overwrite each other.
class NewsViewModel extends ChangeNotifier {
  final NewsRepository _newsRepository;

  /// Pass a fake repository in tests; the app passes nothing and the service
  /// locator supplies the shared one.
  NewsViewModel({NewsRepository? newsRepository})
    : _newsRepository = newsRepository ?? getIt<NewsRepository>();

  bool isLoading = false;
  String? errorMessage;
  List<Article> articles = [];

  Future<void> getNews(String sourceId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      articles = await _newsRepository.getNews(sourceId);
    } on ApiException catch (e) {
      errorMessage = e.message;
      articles = [];
    }

    isLoading = false;
    notifyListeners();
  }
}
