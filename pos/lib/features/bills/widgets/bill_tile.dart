import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/sale_kind.dart';
import '../../../models/sale_summary.dart';

class BillTile extends StatelessWidget {
  const BillTile({super.key, required this.isSelected, required this.summary, required this.onTap});

  static final DateFormat _dateFormat = DateFormat('dd MMM  h:mm a');

  final bool isSelected;

  final SaleSummary summary;

  final VoidCallback onTap;

  bool get _isReturn => summary.kind == SaleKind.saleReturn;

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
                  Text(
                    _isReturn ? '${summary.number}  ·  RETURN' : summary.number,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.listPrimary.copyWith(color: _isReturn ? AppColors.danger : AppColors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    summary.customerName.isEmpty ? _dateFormat.format(summary.createdAt).toUpperCase() : '${_dateFormat.format(summary.createdAt).toUpperCase()}  ·  ${summary.customerName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.listSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: AppSpacing.amountColumn,
              child: Text(_isReturn ? '-${summary.totalCents.asAmount}' : summary.totalCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
            ),
          ],
        ),
      ),
    ),
  );
}
