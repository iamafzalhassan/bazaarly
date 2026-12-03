enum PurchaseOrderStatus {
  open,
  received,
  cancelled;

  String get label => switch (this) {
    PurchaseOrderStatus.open => 'Waiting',
    PurchaseOrderStatus.received => 'Received',
    PurchaseOrderStatus.cancelled => 'Cancelled',
  };

  static PurchaseOrderStatus fromName(String name) => PurchaseOrderStatus.values.where((PurchaseOrderStatus status) => status.name == name).firstOrNull ?? PurchaseOrderStatus.open;
}
