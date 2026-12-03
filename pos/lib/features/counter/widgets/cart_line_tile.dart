import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/cart_line.dart';
import '../../items/widgets/item_tag.dart';
import '../controller/cart_line_serials.dart';

class CartLineTile extends StatelessWidget {
  const CartLineTile({super.key, this.showsVatMark = false, required this.position, required this.line, this.onDecrease, this.onIncrease, this.onTap});

  final bool showsVatMark;

  final int position;

  final CartLine line;

  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final VoidCallback? onTap;

  bool get _hasSteppers => onDecrease != null || onIncrease != null;

  String get _details {
    final String quantity = '${line.qtyMilli.asQuantity} ${line.unit.name}  ×  ${line.unitPriceCents.asLkr}';
    final String priced = line.isPriceOverridden && !line.isQuickSale ? '$quantity  ·  BARGAINED' : quantity;
    final String noted = line.note.isEmpty ? priced : '$priced  ·  ${line.note}';
    final String marked = showsVatMark && line.isVatExempt ? '$noted  ·  VAT EXEMPT' : noted;
    return line.serials.isEmpty ? marked : '$marked  ·  SN ${line.serials.join(', ')}';
  }

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding, vertical: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: AppSpacing.indexColumn,
            child: Text('$position', maxLines: 1, style: AppTextStyles.listSecondary),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(line.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                    ),
                    if (line.tracksSerials) ...<Widget>[const SizedBox(width: AppSpacing.sm), ItemTag(color: line.needsSerials ? AppColors.danger : null, label: line.serialStatus)],
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(_details, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
              ],
            ),
          ),
          if (_hasSteppers) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              icon: const Icon(Icons.remove, size: AppSpacing.iconButton),
              onPressed: onDecrease,
              tooltip: 'One less',
            ),
            IconButton(
              icon: const Icon(Icons.add, size: AppSpacing.iconButton),
              onPressed: onIncrease,
              tooltip: 'One more',
            ),
          ],
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: AppSpacing.amountColumn,
            child: Text(line.amountCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
          ),
        ],
      ),
    ),
  );
}
