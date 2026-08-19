import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/ui/categories_details/cubit/news_list_view.dart';
import 'package:news_app_c19/ui/categories_details/cubit/sources_cubit.dart';
import 'package:news_app_c19/ui/widgets/error_indicator.dart';
import 'package:news_app_c19/utils/app_styles.dart';

/// Cubit twin of `CategoriesDetailsContent`.
///
/// Compare it side by side with the Provider version: the widget tree, the
/// loading/error/empty branches and the TabBar are the same. Only
/// `ChangeNotifierProvider` -> `BlocProvider` and `Consumer` -> `BlocBuilder`
/// changed, and the state is read off `state` instead of the view model.
class CubitCategoriesDetailsContent extends StatelessWidget {
  final CategoryModel categoryModel;

  const CubitCategoriesDetailsContent({
    super.key,
    required this.categoryModel,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SourcesCubit()..getSources(categoryModel.id),
      child: BlocBuilder<SourcesCubit, SourcesState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.errorMessage != null) {
            return ErrorIndicator(
              message: state.errorMessage!,
              onRetry: () =>
                  context.read<SourcesCubit>().getSources(categoryModel.id),
            );
          }

          final sources = state.sources;
          if (sources.isEmpty) {
            return Center(
              child: Text(
                'No sources for this category',
                style: AppStyles.medium14White,
              ),
            );
          }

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
                  tabs: sources
                      .map((source) => Tab(text: source.name))
                      .toList(),
                ),
              ),
              body: TabBarView(
                children: [
                  // One CubitNewsListView per tab, so one NewsCubit per tab.
                  ...sources.map(
                    (source) => CubitNewsListView(sourceId: source.id ?? ''),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
