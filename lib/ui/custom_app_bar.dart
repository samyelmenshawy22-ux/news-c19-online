import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../models/category_model.dart';
import '../utils/app_assets.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final CategoryModel? selectedCategory;

  const CustomAppBar({super.key, this.selectedCategory});

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(
        selectedCategory == null ? 'News App C19' : selectedCategory!.title,
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      actions: [
        IconButton(
          onPressed: () {
            //TODO: Add search functionality
          },
          icon: SvgPicture.asset(AppAssets.searchIc),
        ),
      ],
      centerTitle: true,
    );
  }

  @override
  // TODO: implement preferredSize
  Size get preferredSize => Size(double.infinity, 80);
}
