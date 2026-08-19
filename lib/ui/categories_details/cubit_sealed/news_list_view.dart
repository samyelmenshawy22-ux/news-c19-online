import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/ui/categories_details/cubit_sealed/news_sealed_cubit.dart';
import 'package:news_app_c19/ui/categories_details/news_item.dart';
import 'package:news_app_c19/ui/widgets/error_indicator.dart';
import 'package:news_app_c19/utils/app_styles.dart';

/// Sealed-state twin of `CubitNewsListView`.
///
/// The BlocProvider still lives inside the per-tab widget: one NewsSealedCubit
/// per tab.
class SealedNewsListView extends StatelessWidget {
  final String sourceId;

  const SealedNewsListView({super.key, required this.sourceId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NewsSealedCubit()..getNews(sourceId),
      child: BlocBuilder<NewsSealedCubit, NewsSealedState>(
        builder: (context, state) => switch (state) {
          NewsInitial() || NewsLoading() => const Center(
            child: CircularProgressIndicator(),
          ),
          NewsError(:final message) => ErrorIndicator(
            message: message,
            onRetry: () => context.read<NewsSealedCubit>().getNews(sourceId),
          ),
          NewsSuccess(:final articles) when articles.isEmpty => Center(
            child: Text('No news right now', style: AppStyles.medium14White),
          ),
          NewsSuccess(:final articles) => ListView.separated(
            padding: EdgeInsets.symmetric(vertical: 20),
            itemBuilder: (context, index) => NewsItem(article: articles[index]),
            separatorBuilder: (context, index) => SizedBox(height: 16),
            itemCount: articles.length,
          ),
        },
      ),
    );
  }
}
