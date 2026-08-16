import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:news_app_c19/core/network/dio_client.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/models/source_model.dart';
import 'package:news_app_c19/network/news_api_service.dart';
import 'package:news_app_c19/ui/categories_details/news_listView.dart';
import 'package:news_app_c19/utils/app_styles.dart';

class CategoriesDetailsContent extends StatefulWidget {
  final CategoryModel category;

  const CategoriesDetailsContent({super.key, required this.category});

  @override
  State<CategoriesDetailsContent> createState() =>
      _CategoriesDetailsContentState();
}

class _CategoriesDetailsContentState extends State<CategoriesDetailsContent> {
  final NewsApiService _newsApiService = NewsApiService(DioClient.instance);

  late Future<List<SourceModel>> _sourcesFuture;

  @override
  void initState() {
    super.initState();
    _sourcesFuture = _newsApiService.getSources(
      category: widget.category.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<SourceModel>>(
      future: _sourcesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is DioException
              ? error.message ?? 'Failed to load sources'
              : 'Failed to load sources';
          return Scaffold(
            body: Center(child: Text(message)),
          );
        }
        final sources = snapshot.data ?? [];
        if (sources.isEmpty) {
          return const Scaffold(
            body: Center(child: Text('No sources found for this category')),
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
                tabs: sources.map((source) => Tab(text: source.name)).toList(),
              ),
            ),
            body: TabBarView(
              children: [
                ...sources.map(
                  (source) => NewsListview(
                    newsApiService: _newsApiService,
                    sourceId: source.id,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
