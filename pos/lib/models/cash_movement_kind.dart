enum CashMovementKind {
  openingFloat,
  cashIn,
  cashOut;

  bool get isOut => this == CashMovementKind.cashOut;

  String get label => switch (this) {
    CashMovementKind.openingFloat => 'Opening Float',
    CashMovementKind.cashIn => 'Cash In',
    CashMovementKind.cashOut => 'Cash Out',
  };

  static CashMovementKind fromName(String name) => CashMovementKind.values.where((CashMovementKind kind) => kind.name == name).firstOrNull ?? CashMovementKind.cashIn;
}
