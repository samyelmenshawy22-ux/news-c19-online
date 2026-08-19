import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/cubit_sealed/news_list_view.dart';
import 'package:news_app_c19/ui/categories_details/cubit_sealed/sources_sealed_cubit.dart';
import 'package:news_app_c19/ui/widgets/error_indicator.dart';
import 'package:news_app_c19/utils/app_styles.dart';

/// Sealed-state twin of `CubitCategoriesDetailsContent`.
///
/// The `if (isLoading) ... if (errorMessage != null) ...` chain became one
/// `switch` over the state. Add a fifth case to the sealed class and this
/// switch stops compiling until it is handled.
class SealedCategoriesDetailsContent extends StatelessWidget {
  final CategoryModel categoryModel;

  const SealedCategoriesDetailsContent({
    super.key,
    required this.categoryModel,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SourcesSealedCubit()..getSources(categoryModel.id),
      child: BlocBuilder<SourcesSealedCubit, SourcesSealedState>(
        builder: (context, state) => switch (state) {
          SourcesInitial() || SourcesLoading() => const Center(
            child: CircularProgressIndicator(),
          ),
          SourcesError(:final message) => ErrorIndicator(
            message: message,
            onRetry: () => context.read<SourcesSealedCubit>().getSources(
              categoryModel.id,
            ),
          ),
          SourcesSuccess(:final sources) when sources.isEmpty => Center(
            child: Text(
              'No sources for this category',
              style: AppStyles.medium14White,
            ),
          ),
          SourcesSuccess(:final sources) => _SourcesTabs(sources: sources),
        },
      ),
    );
  }
}

/// Pulled out of the switch so the success branch stays one line.
class _SourcesTabs extends StatelessWidget {
  final List<Source> sources;

  const _SourcesTabs({required this.sources});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: sources.length,

      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 10,

          bottom: TabBar(
            isScrollable: true,
            padding: EdgeInsets.zero,
            tabAlignment: TabAlignment.start,
            unselectedLabelStyle: AppStyles.medium14White,
            labelStyle: AppStyles.bold16White,
            dividerHeight: 0,
            tabs: sources.map((source) => Tab(text: source.name)).toList(),
          ),
        ),
        body: TabBarView(
          children: [
            // One SealedNewsListView per tab, so one NewsSealedCubit per tab.
            ...sources.map(
              (source) => SealedNewsListView(sourceId: source.id ?? ''),
            ),
          ],
        ),
      ),
    );
  }
}
