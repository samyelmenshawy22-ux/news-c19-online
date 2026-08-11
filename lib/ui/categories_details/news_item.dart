import 'package:flutter/material.dart';
import 'package:news_app_c19/utils/app_colors.dart';

class NewsItem extends StatelessWidget {
  const NewsItem({super.key});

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
            child: Image.asset(
              "assets/images/news_img.png",
              fit: BoxFit.cover,
              height: MediaQuery.sizeOf(context).height * .25,
              // color: Colors.amberAccent,
            ),
          ),
          Text(
            "40-year-old man falls 200 feet to his death while canyoneering at national park",
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Row(
            children: [
              Text(
                "By : Jon Haworth",
                style: Theme.of(context).textTheme.labelSmall,
              ),
              Spacer(),
              Text(
                "15 minutes ago",
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
