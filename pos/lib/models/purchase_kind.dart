enum PurchaseKind {
  invoice,
  debitNote;

  static PurchaseKind fromName(String name) => PurchaseKind.values.where((PurchaseKind kind) => kind.name == name).firstOrNull ?? PurchaseKind.invoice;
}
