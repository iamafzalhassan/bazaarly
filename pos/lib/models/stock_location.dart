enum StockLocation {
  shop,
  godown;

  String get label => switch (this) {
    StockLocation.shop => 'Shop',
    StockLocation.godown => 'Godown',
  };
}
