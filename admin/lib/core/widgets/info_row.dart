import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.valueColor = AppColors.textPrimary});

  final String label;
  final String value;

  final Color valueColor;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.label),
      ),
      const SizedBox(width: AppSpacing.md),
      Flexible(
        flex: 2,
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.listPrimary.copyWith(color: valueColor),
          textAlign: TextAlign.end,
        ),
      ),
    ],
  );
}
