import 'item_unit.dart';

enum PriceTier {
  retail,
  wholesale;

  String get label => switch (this) {
    PriceTier.retail => 'Retail',
    PriceTier.wholesale => 'Wholesale',
  };

  int priceOf(ItemUnit unit) => switch (this) {
    PriceTier.retail => unit.retailCents,
    PriceTier.wholesale => unit.wholesaleCents,
  };

  static PriceTier fromName(String name) => PriceTier.values.where((PriceTier tier) => tier.name == name).firstOrNull ?? PriceTier.retail;
}
