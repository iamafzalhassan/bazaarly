enum TaxMode {
  none,
  sscl,
  vat;

  static const int vatRatePercent = 18;

  bool get printsTaxInvoice => this == TaxMode.vat;

  String get label => switch (this) {
    TaxMode.none => 'Not Registered',
    TaxMode.sscl => 'SSCL Only',
    TaxMode.vat => 'VAT and SSCL',
  };

  static TaxMode fromName(String name) => TaxMode.values.where((TaxMode mode) => mode.name == name).firstOrNull ?? TaxMode.none;

  static int vatInside(int totalCents) => (totalCents * vatRatePercent + (100 + vatRatePercent) ~/ 2) ~/ (100 + vatRatePercent);
}
