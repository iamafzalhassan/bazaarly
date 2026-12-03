import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/customer_account.dart';

class CustomerCard extends StatelessWidget {
  const CustomerCard({super.key, this.account, this.onTap});

  final CustomerAccount? account;

  final VoidCallback? onTap;

  String get _details {
    final CustomerAccount? current = account;
    if (current == null) return 'Tap to choose a customer';
    final String owes = 'OWES ${current.balanceCents.asLkr}';
    return current.hasBouncedCheque ? '$owes  ·  BOUNCED CHEQUE' : owes;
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
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        ),
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Row(
          children: <Widget>[
            const Icon(Icons.person_outline, color: AppColors.textSecondary, size: AppSpacing.iconTile),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(account?.customer.name ?? 'Walk-in Customer', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(_details, maxLines: 1, overflow: TextOverflow.ellipsis, style: account?.hasBouncedCheque ?? false ? AppTextStyles.errorHint : AppTextStyles.listSecondary),
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.textTertiary, size: AppSpacing.iconTile),
          ],
        ),
      ),
    ),
  );
}
