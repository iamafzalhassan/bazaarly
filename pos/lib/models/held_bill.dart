import 'cart_line.dart';
import 'customer.dart';
import 'price_tier.dart';

class HeldBill {
  final String id;
  final String label;

  final List<CartLine> lines;

  final Customer? customer;

  final DateTime createdAt;

  final PriceTier tier;

  const HeldBill({required this.id, required this.label, required this.lines, this.customer, required this.createdAt, required this.tier});

  int get totalCents => lines.fold(0, (int sum, CartLine line) => sum + line.amountCents);
}
