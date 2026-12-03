enum QuoteStatus {
  open,
  converted,
  expired;

  String get label => switch (this) {
    QuoteStatus.open => 'OPEN',
    QuoteStatus.converted => 'CONVERTED',
    QuoteStatus.expired => 'EXPIRED',
  };

  static QuoteStatus fromName(String name) => QuoteStatus.values.where((QuoteStatus status) => status.name == name).firstOrNull ?? QuoteStatus.open;
}
