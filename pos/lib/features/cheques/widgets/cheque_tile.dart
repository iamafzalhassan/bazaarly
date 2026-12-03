import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/app_theme.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/cheque.dart';
import '../../../models/cheque_status.dart';

class ChequeTile extends StatelessWidget {
  const ChequeTile({super.key, this.isBusy = false, required this.isDue, required this.cheque, required this.onStatus});

  static final DateFormat _dateFormat = DateFormat('dd MMM yy');

  final bool isBusy;
  final bool isDue;

  final Cheque cheque;

  final ValueChanged<ChequeStatus> onStatus;

  Widget _actions() => switch (cheque.status) {
    ChequeStatus.holding => FilledButton(onPressed: isBusy ? null : () => onStatus(ChequeStatus.deposited), child: const Text('Deposited', maxLines: 1)),
    ChequeStatus.deposited => Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton(onPressed: isBusy ? null : () => onStatus(ChequeStatus.bounced), style: AppTheme.dangerButton, child: const Text('Bounced', maxLines: 1)),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: FilledButton(onPressed: isBusy ? null : () => onStatus(ChequeStatus.cleared), child: const Text('Cleared', maxLines: 1)),
        ),
      ],
    ),
    ChequeStatus.cleared || ChequeStatus.bounced => Text(
      cheque.status.label.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.overline.copyWith(color: cheque.status == ChequeStatus.bounced ? AppColors.danger : AppColors.success),
      textAlign: TextAlign.end,
    ),
  };

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: isDue ? AppColors.warning : AppColors.divider, width: isDue ? AppSpacing.borderFocus : AppSpacing.hairline),
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      color: AppColors.surfaceCard,
    ),
    padding: const EdgeInsets.all(AppSpacing.cardPadding),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(_dateFormat.format(cheque.chequeDate).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                isDue ? 'DEPOSIT NOW' : 'CHEQUE DATE',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: isDue ? AppTextStyles.overline.copyWith(color: AppColors.warning) : AppTextStyles.overline,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(cheque.customerName.isEmpty ? 'WALK-IN CUSTOMER' : cheque.customerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${cheque.bank}  ·  NO ${cheque.number}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(cheque.amountCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(width: AppSpacing.chequeActionsWidth, child: _actions()),
      ],
    ),
  );
}
