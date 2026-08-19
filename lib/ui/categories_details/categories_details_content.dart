import 'package:flutter/material.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/ui/categories_details/news_list_view.dart';
import 'package:news_app_c19/ui/categories_details/sources_view_model.dart';
import 'package:news_app_c19/ui/widgets/error_indicator.dart';
import 'package:news_app_c19/utils/app_styles.dart';
import 'package:provider/provider.dart';

class CategoriesDetailsContent extends StatelessWidget {
  final CategoryModel categoryModel;

  const CategoriesDetailsContent({super.key, required this.categoryModel});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SourcesViewModel()..getSources(categoryModel.id),
      child: Consumer<SourcesViewModel>(
        builder: (context, viewModel, _) {
          if (viewModel.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (viewModel.errorMessage != null) {
            return ErrorIndicator(
              message: viewModel.errorMessage!,
              onRetry: () => viewModel.getSources(categoryModel.id),
            );
          }

          final sources = viewModel.sources;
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
                  ...sources.map(
                    (source) => NewsListview(sourceId: source.id ?? ''),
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
