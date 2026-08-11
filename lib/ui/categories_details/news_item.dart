import 'package:flutter/material.dart';
import 'package:news_app_c19/models/article_model.dart';
import 'package:news_app_c19/utils/app_colors.dart';

class NewsItem extends StatelessWidget {
  final ArticleModel article;

  const NewsItem({super.key, required this.article});

  @override
  Widget build(BuildContext context) {
    final imageHeight = MediaQuery.sizeOf(context).height * .25;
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
            child: article.urlToImage == null
                ? Image.asset(
                    "assets/images/news_img.png",
                    fit: BoxFit.cover,
                    height: imageHeight,
                  )
                : Image.network(
                    article.urlToImage!,
                    fit: BoxFit.cover,
                    height: imageHeight,
                    errorBuilder: (context, error, stackTrace) => Image.asset(
                      "assets/images/news_img.png",
                      fit: BoxFit.cover,
                      height: imageHeight,
                    ),
                  ),
          ),
          Text(
            article.title,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Row(
            children: [
              Text(
                "By : ${article.author ?? article.sourceName}",
                style: Theme.of(context).textTheme.labelSmall,
              ),
              Spacer(),
              Text(
                article.publishedAt.split('T').first,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
