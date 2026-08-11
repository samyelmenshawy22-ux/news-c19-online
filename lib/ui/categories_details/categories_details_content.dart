import 'package:flutter/material.dart';
import 'package:news_app_c19/ui/categories_details/news_listView.dart';
import 'package:news_app_c19/utils/app_styles.dart';

class CategoriesDetailsContent extends StatelessWidget {
  const CategoriesDetailsContent({super.key});

  @override
  Widget build(BuildContext context) {
    List<String> sources = [
      "CNN",
      "CNN",
      "CNN",
      "CNN",
      "CNN",
      "CNN",
      "CNN",
      "CNN",
    ];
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
            tabs: sources.map((source) => Tab(text: source)).toList(),
          ),
        ),
        body: TabBarView(
          children: [
            ...sources.map((source) => NewsListview(sources: sources)),
          ],
        ),
      ),
    );
  }
}
