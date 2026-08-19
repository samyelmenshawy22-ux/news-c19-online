import 'package:flutter/material.dart';
import 'package:news_app_c19/utils/app_styles.dart';

/// Error message plus a retry button.
///
/// Retry is only possible because the ViewModel owns the call: the widget just
/// asks it to run again.
class ErrorIndicator extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorIndicator({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppStyles.medium14White,
            ),
            ElevatedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
