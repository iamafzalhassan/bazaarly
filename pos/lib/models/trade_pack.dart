enum TradePack {
  weight,
  length,
  sizeColour,
  serialWarranty,
  expiryBatch,
  delivery,
  repairs;

  bool get allowsDecimalQuantity => this == TradePack.weight || this == TradePack.length;

  String get examples => switch (this) {
    TradePack.weight => 'Spices, rice, onions, dry food',
    TradePack.length => 'Fabric, saree material, cable, rope',
    TradePack.sizeColour => 'Clothing, shoes, bags',
    TradePack.serialWarranty => 'Phones, electronics, appliances',
    TradePack.expiryBatch => 'Pharmacy, ayurveda, packaged food',
    TradePack.delivery => 'Orders sent to buyers outside Colombo',
    TradePack.repairs => 'Phone and electronics repairs with job cards',
  };

  String get title => switch (this) {
    TradePack.weight => 'Sell by Weight',
    TradePack.length => 'Sell by Length',
    TradePack.sizeColour => 'Sizes and Colours',
    TradePack.serialWarranty => 'Serials and Warranty',
    TradePack.expiryBatch => 'Expiry and Batch',
    TradePack.delivery => 'Outstation Delivery',
    TradePack.repairs => 'Repairs',
  };

  static TradePack? fromName(String name) => TradePack.values.where((TradePack pack) => pack.name == name).firstOrNull;
}
