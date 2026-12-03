import 'item.dart';

class CatalogueEntry {
  static const int expiryWarningDays = 30;

  final int godownMilli;
  final int stockMilli;

  final DateTime? nextExpiry;

  final Item item;

  const CatalogueEntry({this.godownMilli = 0, required this.stockMilli, this.nextExpiry, required this.item});

  bool get isExpiringSoon {
    final DateTime? expiry = nextExpiry;
    return expiry != null && !isOut && expiry.isBefore(DateTime.now().add(const Duration(days: expiryWarningDays)));
  }

  bool get isLow => !isOut && item.isLowAt(stockMilli);
  bool get isOut => stockMilli <= 0;

  static List<Item> variantsOf(List<CatalogueEntry> entries, Item item) {
    if (!item.hasGroup) return <Item>[item];
    return <Item>[
      for (final CatalogueEntry entry in entries)
        if (entry.item.groupId == item.groupId && (entry.item.id == item.id || !entry.item.isArchived)) entry.item,
    ];
  }
}
