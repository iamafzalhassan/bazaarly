import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/purchase_line.dart';
import '../../../models/purchase_order.dart';
import '../../counter/widgets/totals_row.dart';

class PurchaseOrderSheet extends StatelessWidget {
  const PurchaseOrderSheet({super.key, required this.onCancelOrder, required this.onSend, required this.order, required this.onReceive});

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  final Future<void> Function() onCancelOrder;
  final Future<void> Function() onSend;

  final PurchaseOrder order;

  final VoidCallback onReceive;

  Widget _lineRow(PurchaseLine line, int index) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.indexColumn,
          child: Text('${index + 1}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(line.itemName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                line.unitCostCents > 0 ? '${line.qtyMilli.asQuantity} ${line.unitName}  ×  ${line.unitCostCents.asAmount}' : '${line.qtyMilli.asQuantity} ${line.unitName}',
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
          child: Text(line.totalCents > 0 ? line.totalCents.asLkr : '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: '${order.number}  ·  ${order.status.label}',
      children: <Widget>[
        Text('${_dateFormat.format(order.createdAt).toUpperCase()}${order.note.isEmpty ? '' : '  ·  ${order.note}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        for (int index = 0; index < order.lines.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _lineRow(order.lines[index], index)],
        const SizedBox(height: AppSpacing.md),
        const DottedDivider(),
        const SizedBox(height: AppSpacing.md),
        TotalsRow(cents: order.totalCents, isBold: true, label: 'Expected Total'),
        const SizedBox(height: AppSpacing.lg),
        if (order.isOpen) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => unawaited(onCancelOrder()),
                  child: const Text('Cancel Order', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => unawaited(onSend()),
                  child: const Text('Send on WhatsApp', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        SheetActions(
          primary: FilledButton(
            onPressed: order.isOpen ? onReceive : null,
            child: const Text('Goods Arrived', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          secondary: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    ),
  );
}
