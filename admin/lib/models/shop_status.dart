enum ShopStatus {
  active,
  suspended;

  String get label => switch (this) {
    ShopStatus.active => 'Active',
    ShopStatus.suspended => 'Suspended',
  };

  static ShopStatus fromName(String name) => ShopStatus.values.where((ShopStatus status) => status.name == name).firstOrNull ?? ShopStatus.active;
}
