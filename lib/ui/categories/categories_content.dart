import 'package:flutter/material.dart';
import 'package:news_app_c19/models/category_model.dart';

import 'category_item.dart';

class CategoriesContent extends StatelessWidget {
  final void Function(CategoryModel) onCategoryClicked;

  const CategoriesContent({super.key, required this.onCategoryClicked});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Good Morning\nHere is Some News For You",
            style: theme.textTheme.headlineMedium,
          ),
          SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              itemBuilder: (context, index) => GestureDetector(
                onTap: () {
                  onCategoryClicked(CategoryModel.categories[index]);
                },
                child: CategoryItem(index: index),
              ),
              separatorBuilder: (context, index) => SizedBox(height: 16),
              itemCount: CategoryModel.categories.length,
            ),
          ),
        ],
      ),
    );
  }
}
