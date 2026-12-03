import 'package:flutter/material.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/price_tier.dart';
import '../../items/view/item_row.dart';
import 'item_card.dart';

class VariantPickerSheet extends StatelessWidget {
  const VariantPickerSheet({super.key, required this.variants, required this.tier, required this.onPick});

  final List<CatalogueEntry> variants;

  final PriceTier tier;

  final ValueChanged<CatalogueEntry> onPick;

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: ItemRow.shortestName(variants),
    children: <Widget>[
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: AppSpacing.pickerListHeight),
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(crossAxisSpacing: AppSpacing.md, mainAxisExtent: AppSpacing.itemCardHeight, mainAxisSpacing: AppSpacing.md, maxCrossAxisExtent: AppSpacing.itemCardMaxWidth),
          itemBuilder: (BuildContext context, int index) => ItemCard(
            isDimmed: variants[index].isOut,
            entry: variants[index],
            onTap: () {
              Navigator.of(context).pop();
              onPick(variants[index]);
            },
            tier: tier,
          ),
          itemCount: variants.length,
          shrinkWrap: true,
        ),
      ),
    ],
  );
}
