import 'package:flutter/material.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';

class TotalsRow extends StatelessWidget {
  const TotalsRow({super.key, this.isBold = false, required this.cents, required this.label});

  final bool isBold;

  final int cents;

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: isBold ? AppTextStyles.sectionHeading : AppTextStyles.label),
      ),
      const SizedBox(width: AppSpacing.md),
      Text(cents.asLkr, maxLines: 1, style: isBold ? AppTextStyles.totalsValueBold : AppTextStyles.totalsValue),
    ],
  );
}
