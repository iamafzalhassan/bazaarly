import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/ledger_entry.dart';

class LedgerRow extends StatelessWidget {
  const LedgerRow({super.key, required this.entry});

  static final DateFormat _dateFormat = DateFormat('dd MMM yy');

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text(_dateFormat.format(entry.createdAt).toUpperCase(), maxLines: 1, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(entry.kind.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              if (entry.note.isNotEmpty) const SizedBox(height: AppSpacing.xxs),
              if (entry.note.isNotEmpty) Text(entry.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(
            entry.isDebit ? '+${entry.amountCents.asAmount}' : '-${(-entry.amountCents).asAmount}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.amount.copyWith(color: entry.isDebit ? AppColors.danger : AppColors.success),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
}
