import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';

class SetupStepList extends StatelessWidget {
  const SetupStepList({super.key, required this.currentIndex, required this.titles});

  final int currentIndex;

  final List<String> titles;

  Widget _row(int index) {
    final bool isDone = index < currentIndex;
    final bool isCurrent = index == currentIndex;
    return SizedBox(
      height: AppSpacing.touchTarget,
      child: Row(
        children: <Widget>[
          Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: isCurrent || isDone ? AppColors.primary : AppColors.surfaceField, shape: BoxShape.circle),
            height: AppSpacing.indexColumn,
            width: AppSpacing.indexColumn,
            child: isDone
                ? const Icon(Icons.check, color: AppColors.primaryOn, size: AppSpacing.iconHint)
                : Text(
                    '${index + 1}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.overline.copyWith(color: isCurrent ? AppColors.primaryOn : AppColors.textSecondary),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(titles[index], maxLines: 1, overflow: TextOverflow.ellipsis, style: isCurrent ? AppTextStyles.listPrimary : AppTextStyles.listSecondary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: <Widget>[for (int index = 0; index < titles.length; index++) _row(index)]);
}
