import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:news_app_c19/models/article_model.dart';
import 'package:news_app_c19/network/news_api_service.dart';
import 'package:news_app_c19/ui/categories_details/news_item.dart';

class NewsListview extends StatefulWidget {
  final NewsApiService newsApiService;
  final String sourceId;

  const NewsListview({
    super.key,
    required this.newsApiService,
    required this.sourceId,
  });

  @override
  State<NewsListview> createState() => _NewsListviewState();
}

class _NewsListviewState extends State<NewsListview> {
  late Future<List<ArticleModel>> _articlesFuture;

  @override
  void initState() {
    super.initState();
    _articlesFuture = widget.newsApiService.getTopHeadlines(
      sourceId: widget.sourceId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ArticleModel>>(
      future: _articlesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is DioException
              ? error.message ?? 'Failed to load articles'
              : 'Failed to load articles';
          return Center(child: Text(message));
        }
        final articles = snapshot.data ?? [];
        if (articles.isEmpty) {
          return const Center(child: Text('No articles found'));
        }
        return ListView.separated(
          padding: EdgeInsets.symmetric(vertical: 20),
          itemBuilder: (context, index) => NewsItem(article: articles[index]),
          separatorBuilder: (context, index) => SizedBox(height: 16),
          itemCount: articles.length,
        );
      },
    );
  }
}
