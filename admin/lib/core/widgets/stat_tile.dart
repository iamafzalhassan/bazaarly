import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.valueColor = AppColors.textPrimary});

  final String label;
  final String value;

  final Color valueColor;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.divider),
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      color: AppColors.surfaceCard,
    ),
    padding: const EdgeInsets.all(AppSpacing.cardPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.xs),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.totalsValueBold.copyWith(color: valueColor),
        ),
      ],
    ),
  );
}

class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      for (int index = 0; index < children.length; index++) ...<Widget>[if (index > 0) const SizedBox(width: AppSpacing.md), Expanded(child: children[index])],
    ],
  );
}
