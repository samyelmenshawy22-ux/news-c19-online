import 'package:flutter/material.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/utils/app_colors.dart';
import 'package:timeago/timeago.dart' as timeago;

class NewsItem extends StatelessWidget {
  final Article article;

  const NewsItem({super.key, required this.article});

  String getTimeAgo(String timeStamp) {
    // [DateTime] formatted as String.
    var convertedTimestamp = DateTime.parse(
      timeStamp,
    ); // Converting into [DateTime] object
    // var result = GetTimeAgo.parse(convertedTimestamp);
    final result = timeago.format(convertedTimestamp);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      padding: EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.whiteColor, width: 2),
      ),
      child: Column(
        spacing: 10,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.network(
              article.urlToImage ??
                  'https://elhamygroup.com/assets/news-placeholder.png',
              fit: BoxFit.cover,
              height: MediaQuery.sizeOf(context).height * .25,
              // color: Colors.amberAccent,
            ),
          ),
          Text(
            article.title ?? '',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Row(
            children: [
              Text(
                "By : ${article.author ?? "Unknown"}",
                style: Theme.of(context).textTheme.labelSmall,
              ),
              Spacer(),
              Text(
                article.publishedAt == null
                    ? "UnKnown"
                    : "Date : ${getTimeAgo(article.publishedAt!)}",
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
