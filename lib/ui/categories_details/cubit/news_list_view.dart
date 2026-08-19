import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/ui/categories_details/cubit/news_cubit.dart';
import 'package:news_app_c19/ui/categories_details/news_item.dart';
import 'package:news_app_c19/ui/widgets/error_indicator.dart';
import 'package:news_app_c19/utils/app_styles.dart';

/// Cubit twin of `NewsListview`. `ChangeNotifierProvider` became `BlocProvider`
/// and `Consumer` became `BlocBuilder`; everything below that is identical.
///
/// The [BlocProvider] stays *inside* this per-tab widget on purpose. Moving it
/// above the TabBarView would give every tab the same cubit, so the tabs would
/// overwrite each other's articles.
class CubitNewsListView extends StatelessWidget {
  final String sourceId;

  const CubitNewsListView({super.key, required this.sourceId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NewsCubit()..getNews(sourceId),
      child: BlocBuilder<NewsCubit, NewsState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.errorMessage != null) {
            return ErrorIndicator(
              message: state.errorMessage!,
              onRetry: () => context.read<NewsCubit>().getNews(sourceId),
            );
          }

          final articles = state.articles;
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
