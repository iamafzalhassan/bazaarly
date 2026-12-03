import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/stock_take.dart';
import '../../counter/widgets/totals_row.dart';

class StockTakeSheet extends StatelessWidget {
  const StockTakeSheet({super.key, required this.take});

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy h:mm a');

  final StockTake take;

  Widget _lineRow(StockTakeLine line) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(line.itemName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'SYSTEM ${line.systemMilli.asQuantity}  ·  COUNTED ${line.countedMilli.asQuantity} ${line.unitName}  ·  ${line.differenceMilli > 0 ? '+' : ''}${line.differenceMilli.asQuantity}',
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
          child: Text(
            line.valueCents.asAmount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.amount.copyWith(color: line.valueCents < 0 ? AppColors.danger : AppColors.success),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final List<StockTakeLine> different = take.lines.where((StockTakeLine line) => line.differenceMilli != 0).toList();
    return SingleChildScrollView(
      child: SheetFrame(
        title: '${take.number}  ·  ${take.location.label}',
        children: <Widget>[
          Text('${_dateFormat.format(take.createdAt).toUpperCase()}  ·  ${take.staffName}  ·  ${take.lines.length} COUNTED', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
          if (different.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text('Every count matched the system.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ),
          for (int index = 0; index < different.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _lineRow(different[index])],
          const SizedBox(height: AppSpacing.md),
          const DottedDivider(),
          const SizedBox(height: AppSpacing.md),
          TotalsRow(cents: take.valueCents, isBold: true, label: take.valueCents < 0 ? 'Stock Lost at Cost' : 'Stock Found at Cost'),
          const SizedBox(height: AppSpacing.lg),
          const DottedDivider(),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
