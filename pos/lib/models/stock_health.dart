enum StockHealthKind {
  dead,
  slow;

  String get label => switch (this) {
    StockHealthKind.dead => 'Dead Stock',
    StockHealthKind.slow => 'Slow Moving',
  };
}

class StockHealth {
  static const int coverDaysLimit = 180;
  static const int windowDays = 90;

  final int costCents;
  final int soldMilli;
  final int stockMilli;

  final String itemId;
  final String name;
  final String unitName;

  final DateTime? lastSoldAt;

  final StockHealthKind kind;

  const StockHealth({required this.costCents, required this.soldMilli, required this.stockMilli, required this.itemId, required this.name, required this.unitName, this.lastSoldAt, required this.kind});

  int get coverDays => soldMilli <= 0 ? 0 : stockMilli * windowDays ~/ soldMilli;
  int get valueCents => (stockMilli * costCents + 500) ~/ 1000;

  static StockHealthKind? kindOf({required int soldMilli, required int stockMilli, required bool isNew}) {
    if (stockMilli <= 0) return null;
    if (soldMilli <= 0) return isNew ? null : StockHealthKind.dead;
    return stockMilli * windowDays ~/ soldMilli > coverDaysLimit ? StockHealthKind.slow : null;
  }
}
