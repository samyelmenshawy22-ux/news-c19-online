import 'package:flutter/material.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/ui/categories/categories_content.dart';
import 'package:news_app_c19/ui/categories_details/categories_details_content.dart';
import 'package:news_app_c19/ui/categories_details/cubit/categories_details_content.dart';
import 'package:news_app_c19/ui/categories_details/cubit_sealed/categories_details_content.dart';
import 'package:news_app_c19/utils/app_assets.dart';
import 'package:news_app_c19/utils/app_colors.dart';

import '../custom_app_bar.dart';

/// The three state-management versions of the same screen.
///
/// 1. [StateApproach.provider]   - ChangeNotifier + notifyListeners + Consumer
/// 2. [StateApproach.cubit]      - Cubit + emit + BlocBuilder, same three fields
/// 3. [StateApproach.cubitSealed] - Cubit + sealed states + switch
///
/// Everything below the state layer (repository, api service, models, error
/// handling) is shared by all three.
enum StateApproach { provider, cubit, cubitSealed }

/// Flip this one line and hot reload to switch versions.
const kApproach = StateApproach.provider;

class HomeScreen extends StatefulWidget {
  static const String routeName = 'home-screen';

  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      drawer: Drawer(
        backgroundColor: AppColors.blackColor,

        child: ListView(
          // Important: Remove any padding from the ListView.
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Colors.white),
              child: Center(
                child: Text(
                  'News App',
                  style: Theme.of(context).textTheme.displayLarge,
                ),
              ),
            ),
            ListTile(
              title: Row(
                children: [
                  Image.asset(AppAssets.homeIcon),
                  // SvgPicture.asset(AppAssets.homeIc),
                  const SizedBox(width: 10),
                  Text(
                    'Go To Home',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ],
              ),
              // trailing: const Text('Item 1'),
              onTap: () {
                onDrawerClicked();
                Navigator.pop(context);
                // Update the state of the app.
                // ...
              },
            ),
          ],
        ),
      ),
      appBar: CustomAppBar(),
      // body: CategoriesContent(),
      body: selectedCategory == null
          ? CategoriesContent(onCategoryClicked: onCategoryClicked)
          : buildCategoryDetails(selectedCategory!),
    );
  }

  /// The single place the three versions differ. Same key on every branch, so
  /// picking another category rebuilds the state from scratch.
  Widget buildCategoryDetails(CategoryModel category) {
    final key = ValueKey(category.id);
    return switch (kApproach) {
      StateApproach.provider => CategoriesDetailsContent(
        key: key,
        categoryModel: category,
      ),
      StateApproach.cubit => CubitCategoriesDetailsContent(
        key: key,
        categoryModel: category,
      ),
      StateApproach.cubitSealed => SealedCategoriesDetailsContent(
        key: key,
        categoryModel: category,
      ),
    };
  }

  CategoryModel? selectedCategory;

  onCategoryClicked(CategoryModel category) {
    setState(() {
      selectedCategory = category;
    });
    print("onCategoryClicked");
  }

  onDrawerClicked() {
    setState(() {
      selectedCategory = null;
    });
    print("onDrawerClicked");
  }
}
