import 'package:flutter/material.dart';
import 'package:news_app_c19/ui/categories_details/news_item.dart';
import 'package:news_app_c19/ui/categories_details/news_view_model.dart';
import 'package:news_app_c19/ui/widgets/error_indicator.dart';
import 'package:news_app_c19/utils/app_styles.dart';
import 'package:provider/provider.dart';

class NewsListview extends StatelessWidget {
  final String sourceId;

  const NewsListview({super.key, required this.sourceId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => NewsViewModel()..getNews(sourceId),
      child: Consumer<NewsViewModel>(
        builder: (context, viewModel, _) {
          if (viewModel.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (viewModel.errorMessage != null) {
            return ErrorIndicator(
              message: viewModel.errorMessage!,
              onRetry: () => viewModel.getNews(sourceId),
            );
          }

          final articles = viewModel.articles;
          if (articles.isEmpty) {
            return Center(
              child: Text('No news right now', style: AppStyles.medium14White),
            );
          }

          return ListView.separated(
            padding: EdgeInsets.symmetric(vertical: 20),
            itemBuilder: (context, index) => NewsItem(article: articles[index]),
            separatorBuilder: (context, index) => SizedBox(height: 16),
            itemCount: articles.length,
          );
        },
      ),
    );
  }
}
