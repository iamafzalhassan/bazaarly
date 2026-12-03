enum LedgerKind {
  opening,
  creditSale,
  payment,
  bouncedCheque,
  saleReturn,
  adjustment,
  purchase,
  paidOut,
  writeOff,
  debitNote;

  String get label => switch (this) {
    LedgerKind.opening => 'Opening Balance',
    LedgerKind.creditSale => 'Credit Sale',
    LedgerKind.payment => 'Payment Received',
    LedgerKind.bouncedCheque => 'Cheque Bounced',
    LedgerKind.saleReturn => 'Goods Returned',
    LedgerKind.adjustment => 'Adjustment',
    LedgerKind.purchase => 'Goods Received',
    LedgerKind.paidOut => 'Paid to Supplier',
    LedgerKind.writeOff => 'Bad Debt Written Off',
    LedgerKind.debitNote => 'Goods Sent Back',
  };

  static LedgerKind fromName(String name) => LedgerKind.values.where((LedgerKind kind) => kind.name == name).firstOrNull ?? LedgerKind.adjustment;
}
