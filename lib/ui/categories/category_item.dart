import 'package:flutter/material.dart';
import 'package:news_app_c19/models/category_model.dart';
import 'package:news_app_c19/utils/app_colors.dart';

class CategoryItem extends StatelessWidget {
  final int index;

  const CategoryItem({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final categoryModel = CategoryModel.categories[index];
    final isEven = index % 2 == 0;
    final height = MediaQuery.sizeOf(context).height;
    final width = MediaQuery.sizeOf(context).width;
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadiusGeometry.all(Radius.circular(30)),
          child: Image.asset(categoryModel.imagePath),
        ),
        Positioned(
          bottom: 16,
          right: isEven ? 16 : null,
          left: isEven ? null : 16,
          child: ViewAllWidget(isEven: isEven),
        ),
      ],
    );
  }
}

class ViewAllWidget extends StatelessWidget {
  final bool isEven;

  const ViewAllWidget({super.key, this.isEven = false});

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final width = MediaQuery.sizeOf(context).width;
    return Container(
      height: 54,
      width: 169,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(84),
      ),
      child: Row(
        textDirection: isEven ? TextDirection.ltr : TextDirection.rtl,
        children: [
          Spacer(),
          Text("View All", style: Theme.of(context).textTheme.labelLarge),
          Spacer(),
          CircleAvatar(
            backgroundColor: AppColors.blackColor,
            radius: 25,
            child: Icon(
              isEven ? Icons.arrow_forward_ios : Icons.arrow_back_ios,
              color: AppColors.whiteColor,
              size: 25,
            ),
          ),
          // Container(
          //   alignment: Alignment.center,
          //   // height: double.infinity,
          //   // width: 24,
          //   // padding: EdgeInsets.symmetric(vertical: 20),
          //   // margin: EdgeInsets.all(10),
          //   decoration: BoxDecoration(
          //     shape: BoxShape.circle,
          //     color: AppColors.blackColor,
          //   ),
          //   child: Icon(Icons.arrow_forward_ios, color: Colors.white, size: 30),
          // ),
        ],
      ),
    );
  }
}
