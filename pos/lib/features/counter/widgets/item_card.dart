import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/price_tier.dart';
import '../../items/view/item_row.dart';
import '../../items/widgets/stock_style.dart';

class ItemCard extends StatelessWidget {
  const ItemCard({super.key, this.isDimmed = false, this.variants = const <CatalogueEntry>[], required this.entry, required this.tier, required this.onTap});

  final bool isDimmed;

  final List<CatalogueEntry> variants;

  final CatalogueEntry entry;

  final PriceTier tier;

  final VoidCallback onTap;

  bool get _isGroup => variants.length > 1;

  int get _groupStockMilli => variants.fold(0, (int sum, CatalogueEntry variant) => sum + variant.stockMilli);

  String get _price {
    if (!_isGroup) return tier.priceOf(entry.item.baseUnit).asLkr;
    final List<int> prices = variants.map((CatalogueEntry variant) => tier.priceOf(variant.item.baseUnit)).toList()..sort();
    return prices.first == prices.last ? prices.first.asLkr : 'FROM ${prices.first.asLkr}';
  }

  String get _subtitle {
    if (_isGroup) return '${variants.length} VARIANTS';
    return entry.item.code.isEmpty ? entry.item.baseUnit.name : '${entry.item.code}  ·  ${entry.item.baseUnit.name}';
  }

  String get _title => _isGroup ? ItemRow.shortestName(variants) : entry.item.name;

  TextStyle get _stockStyle {
    if (!_isGroup) return entry.stockStyle;
    return _groupStockMilli > 0 ? AppTextStyles.listSecondary : AppTextStyles.errorHint;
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (_isGroup) ...<Widget>[const Icon(Icons.layers_outlined, color: AppColors.textSecondary, size: AppSpacing.iconInline), const SizedBox(width: AppSpacing.xs)],
                Expanded(
                  child: Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: isDimmed ? AppTextStyles.listPrimary.copyWith(color: AppColors.textDisabled) : AppTextStyles.listPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(_subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            const Spacer(),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _price,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: isDimmed ? AppTextStyles.amount.copyWith(color: AppColors.textDisabled) : AppTextStyles.amount,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text((_isGroup ? _groupStockMilli : entry.stockMilli).asQuantity, maxLines: 1, style: _stockStyle),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
