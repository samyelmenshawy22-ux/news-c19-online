import 'package:flutter/material.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';
import 'package:news_app_c19/ui/categories_details/news_item.dart';

import '../../core/dio_client.dart';
import '../../core/news_api_service.dart';
import '../../utils/app_styles.dart';

class NewsListview extends StatefulWidget {
  final List<Source> sources;
  final String? sourceId;

  const NewsListview({super.key, required this.sources, this.sourceId});

  @override
  State<NewsListview> createState() => _NewsListviewState();
}

class _NewsListviewState extends State<NewsListview> {
  final NewsApiService newsApiService = NewsApiService(DioClient.instance);
  late Future<List<Article>> newsFuture;

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    newsFuture = newsApiService.getNews(widget.sourceId ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: newsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          return Text(
            'Error: ${snapshot.error}',
            style: AppStyles.medium14White,
          );
        } else {
          final news = snapshot.data!;
          return ListView.separated(
            padding: EdgeInsets.symmetric(vertical: 20),
            itemBuilder: (context, index) => NewsItem(article: news[index]),
            separatorBuilder: (context, index) => SizedBox(height: 16),
            itemCount: news.length,
          );
        }
      },
    );
  }
}
