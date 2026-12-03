import 'cart_line.dart';
import 'customer.dart';
import 'price_tier.dart';
import 'quote_status.dart';

class Quote {
  static const int defaultValidDays = 14;

  static const List<int> validDayChoices = <int>[7, 14, 30];

  final int totalCents;

  final String id;
  final String label;
  final String number;

  final List<CartLine> lines;

  final Customer? customer;

  final DateTime createdAt;
  final DateTime expiresAt;

  final PriceTier tier;

  final QuoteStatus status;

  const Quote({required this.totalCents, required this.id, required this.label, required this.number, required this.lines, this.customer, required this.createdAt, required this.expiresAt, required this.tier, required this.status});

  String get customerName => customer?.name ?? '';

  QuoteStatus statusAt(DateTime now) => status == QuoteStatus.open && now.isAfter(expiresAt) ? QuoteStatus.expired : status;

  bool matches(String query) {
    final String needle = query.trim().toUpperCase();
    return needle.isEmpty || number.contains(needle) || label.contains(needle) || customerName.contains(needle) || lines.any((CartLine line) => line.description.contains(needle));
  }

  @override
  String toString() => 'Quote($number)';
}
