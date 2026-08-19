import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:news_app_c19/core/dio_client.dart';
import 'package:news_app_c19/core/news_api_service.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/ui/categories_details/news_listView.dart';
import 'package:news_app_c19/utils/app_styles.dart';

import '../../models/sources_response.dart';

class CategoriesDetailsContent extends StatefulWidget {
  final CategoryModel categoryModel;

  const CategoriesDetailsContent({super.key, required this.categoryModel});

  @override
  State<CategoriesDetailsContent> createState() =>
      _CategoriesDetailsContentState();
}

class _CategoriesDetailsContentState extends State<CategoriesDetailsContent> {
  final NewsApiService newsApiService = NewsApiService(DioClient.instance);
  late Future<List<Source>> sourcesFuture;

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    sourcesFuture = newsApiService.getSources(widget.categoryModel.id);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: sourcesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is DioException
              ? error.message
              : 'Unknown error';
          return Text(
            'Error: ${snapshot.error}',
            style: AppStyles.medium14White,
          );
        } else {
          final sources = snapshot.data!;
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
                    (source) =>
                        NewsListview(sources: sources, sourceId: source.id),
                  ),
                ],
              ),
            ),
          );
        }
      },
    );
  }
}
