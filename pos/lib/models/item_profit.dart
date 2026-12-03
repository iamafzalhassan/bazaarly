class ItemProfit {
  final int costCents;
  final int linesWithoutCost;
  final int qtyMilli;
  final int revenueCents;

  final String name;
  final String unitName;

  const ItemProfit({required this.costCents, required this.linesWithoutCost, required this.qtyMilli, required this.revenueCents, required this.name, required this.unitName});

  bool get hasCost => linesWithoutCost == 0;

  int get marginPercent => revenueCents <= 0 ? 0 : profitCents * 100 ~/ revenueCents;
  int get profitCents => revenueCents - costCents;
}
