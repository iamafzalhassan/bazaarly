enum SaleKind {
  sale,
  saleReturn;

  String get label => switch (this) {
    SaleKind.sale => 'Sale',
    SaleKind.saleReturn => 'Return',
  };

  static SaleKind fromName(String name) => SaleKind.values.where((SaleKind kind) => kind.name == name).firstOrNull ?? SaleKind.sale;
}
