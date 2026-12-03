import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/customer_account.dart';

class AccountTile extends StatelessWidget {
  const AccountTile({super.key, required this.isSelected, required this.account, required this.onTap});

  final bool isSelected;

  final CustomerAccount account;

  final VoidCallback onTap;

  String get _details {
    final String tier = account.customer.tier.label.toUpperCase();
    final String base = account.customer.phone.isEmpty ? tier : '${account.customer.phone}  ·  $tier';
    return account.hasBouncedCheque ? '$base  ·  BOUNCED CHEQUE' : base;
  }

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
                  Text(account.customer.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(_details, maxLines: 1, overflow: TextOverflow.ellipsis, style: account.hasBouncedCheque ? AppTextStyles.errorHint : AppTextStyles.listSecondary),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: AppSpacing.amountColumn,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    account.balanceCents.asLkr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.amount.copyWith(color: account.balanceCents > 0 ? AppColors.danger : AppColors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    account.balanceCents > 0
                        ? 'OWES'
                        : account.balanceCents < 0
                        ? 'ADVANCE'
                        : 'SETTLED',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.listSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
