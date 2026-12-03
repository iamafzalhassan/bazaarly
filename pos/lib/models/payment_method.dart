enum PaymentMethod {
  cash,
  card,
  bankTransfer,
  lankaQr,
  cheque,
  credit;

  bool get isCash => this == PaymentMethod.cash;
  bool get needsCustomer => this == PaymentMethod.cheque || this == PaymentMethod.credit;
  bool get takesReference => this == PaymentMethod.card || this == PaymentMethod.bankTransfer || this == PaymentMethod.lankaQr;

  String get label => switch (this) {
    PaymentMethod.cash => 'Cash',
    PaymentMethod.card => 'Card',
    PaymentMethod.bankTransfer => 'Bank',
    PaymentMethod.lankaQr => 'LankaQR',
    PaymentMethod.cheque => 'Cheque',
    PaymentMethod.credit => 'Credit',
  };

  static PaymentMethod fromName(String name) => PaymentMethod.values.where((PaymentMethod method) => method.name == name).firstOrNull ?? PaymentMethod.cash;
}
