import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item_unit.dart';
import 'item_tag.dart';
import 'stock_style.dart';

class ItemTile extends StatelessWidget {
  const ItemTile({super.key, required this.isSelected, required this.entry, required this.onTap});

  static final DateFormat _expiryFormat = DateFormat('dd MMM yy');

  final bool isSelected;

  final CatalogueEntry entry;

  final VoidCallback onTap;

  String get _details {
    final String units = entry.item.units.map((ItemUnit unit) => unit.name).join(' / ');
    final String base = entry.item.code.isEmpty ? units : '${entry.item.code}  ·  $units';
    final DateTime? expiry = entry.nextExpiry;
    return expiry == null ? base : '$base  ·  EXP ${_expiryFormat.format(expiry).toUpperCase()}';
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
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(entry.item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                      ),
                      if (entry.item.isVatExempt) ...<Widget>[const SizedBox(width: AppSpacing.sm), const ItemTag(label: 'VAT FREE')],
                      if (entry.item.tracksSerials) ...<Widget>[const SizedBox(width: AppSpacing.sm), const ItemTag(label: 'SERIAL')],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(_details, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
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
                  Text(entry.item.baseUnit.retailCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount),
                  const SizedBox(height: AppSpacing.xxs),
                  Text('${entry.stockMilli.asQuantity} ${entry.item.baseUnit.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: entry.stockStyle),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
