import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

class SelectableTile extends StatelessWidget {
  const SelectableTile({super.key, required this.isSelected, required this.subtitle, required this.title, required this.onTap});

  final bool isSelected;

  final String subtitle;
  final String title;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
    clipBehavior: Clip.antiAlias,
    color: AppColors.surfaceCard,
    child: InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: isSelected ? AppColors.primary : AppColors.divider, width: isSelected ? AppSpacing.borderFocus : AppSpacing.hairline),
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        ),
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(isSelected ? Icons.check_circle : Icons.radio_button_unchecked, color: isSelected ? AppColors.primary : AppColors.textDisabled, size: AppSpacing.iconTile),
          ],
        ),
      ),
    ),
  );
}
