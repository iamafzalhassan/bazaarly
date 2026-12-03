import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

extension ContextSnackBars on BuildContext {
  static const int _maxLines = 2;
  static const int _visibleSeconds = 5;

  void showBriefSnackBar(String message, {SnackBarAction? action}) => _showSnackBar(message, AppColors.surfaceInverse, action);

  void showSuccessSnackBar(String message) => _showSnackBar(message, AppColors.success, null);

  void showErrorSnackBar(String message) => _showSnackBar(message, AppColors.danger, null);

  void _showSnackBar(String message, Color background, SnackBarAction? action) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          action: action,
          backgroundColor: background,
          behavior: SnackBarBehavior.fixed,
          content: Text(message, maxLines: _maxLines, overflow: TextOverflow.ellipsis, style: AppTextStyles.snack),
          duration: const Duration(seconds: _visibleSeconds),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding, vertical: AppSpacing.lg),
        ),
      );
  }
}
