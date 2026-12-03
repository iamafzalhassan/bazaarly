import 'package:flutter/material.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/selectable_tile.dart';
import '../../../models/trade_pack.dart';

class TradePacksSection extends StatelessWidget {
  const TradePacksSection({super.key, required this.selected, required this.onToggle});

  static const int _columns = 2;

  final List<TradePack> selected;

  final ValueChanged<TradePack> onToggle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'WHAT YOU SELL'),
      LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double tileWidth = (constraints.maxWidth - AppSpacing.md * (_columns - 1)) / _columns;
          return Wrap(
            runSpacing: AppSpacing.md,
            spacing: AppSpacing.md,
            children: <Widget>[
              for (final TradePack pack in TradePack.values)
                SizedBox(
                  width: tileWidth,
                  child: SelectableTile(isSelected: selected.contains(pack), onTap: () => onToggle(pack), subtitle: pack.examples, title: pack.title),
                ),
            ],
          );
        },
      ),
    ],
  );
}
