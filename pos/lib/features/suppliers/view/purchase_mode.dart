enum PurchaseMode {
  invoice,
  debitNote,
  order;

  bool get isInvoice => this == PurchaseMode.invoice;
  bool get isOrder => this == PurchaseMode.order;
  bool get needsCost => this != PurchaseMode.order;

  String get costLabel => this == PurchaseMode.order ? 'Expected Cost per' : 'Cost per';

  String get numberLabel => switch (this) {
    PurchaseMode.invoice => 'Invoice Number',
    PurchaseMode.debitNote => 'Debit Note Number',
    PurchaseMode.order => 'Note for the Supplier (Optional)',
  };

  String get qtyLabel => switch (this) {
    PurchaseMode.invoice => 'Received in',
    PurchaseMode.debitNote => 'Sending Back in',
    PurchaseMode.order => 'Order in',
  };

  String get saveLabel => switch (this) {
    PurchaseMode.invoice => 'Save Invoice',
    PurchaseMode.debitNote => 'Save Debit Note',
    PurchaseMode.order => 'Save Order',
  };

  String get title => switch (this) {
    PurchaseMode.invoice => 'New Invoice',
    PurchaseMode.debitNote => 'Send Goods Back',
    PurchaseMode.order => 'New Purchase Order',
  };
}
