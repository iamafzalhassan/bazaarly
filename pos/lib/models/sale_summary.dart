import 'sale_kind.dart';

class SaleSummary {
  final int totalCents;

  final String customerName;
  final String id;
  final String number;
  final String searchText;

  final DateTime createdAt;

  final SaleKind kind;

  const SaleSummary({required this.totalCents, required this.customerName, required this.id, required this.number, this.searchText = '', required this.createdAt, required this.kind});

  bool matches(String query) {
    final String needle = query.trim().toUpperCase();
    return needle.isEmpty || number.contains(needle) || customerName.contains(needle) || searchText.contains(needle);
  }
}
