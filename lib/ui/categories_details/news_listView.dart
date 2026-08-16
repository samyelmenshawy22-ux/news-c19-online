import 'package:flutter/material.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/news_item.dart';

class NewsListview extends StatelessWidget {
  final List<Source> sources;

  const NewsListview({super.key, required this.sources});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: EdgeInsets.symmetric(vertical: 20),
      itemBuilder: (context, index) => NewsItem(),
      separatorBuilder: (context, index) => SizedBox(height: 16),
      itemCount: sources.length,
    );
  }
}
