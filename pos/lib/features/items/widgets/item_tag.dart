import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';

class ItemTag extends StatelessWidget {
  const ItemTag({super.key, required this.label, this.color});

  final String label;

  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppSpacing.radiusField), color: AppColors.surfaceSunken),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: color == null ? AppTextStyles.overline : AppTextStyles.overline.copyWith(color: color),
    ),
  );
}
