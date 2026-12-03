import 'purchase_kind.dart';

class Purchase {
  static const String consignmentNote = 'ON CONSIGNMENT';

  final int discountCents;
  final int freightCents;
  final int lineCount;
  final int totalCents;
  final int vatCents;

  final String id;
  final String invoiceNo;
  final String note;

  final DateTime createdAt;

  final PurchaseKind kind;

  const Purchase({
    this.discountCents = 0,
    this.freightCents = 0,
    required this.lineCount,
    required this.totalCents,
    this.vatCents = 0,
    required this.id,
    required this.invoiceNo,
    required this.note,
    required this.createdAt,
    this.kind = PurchaseKind.invoice,
  });

  bool get hasExtras => discountCents != 0 || freightCents != 0 || vatCents != 0;
  bool get isConsignment => note == consignmentNote;
  bool get isDebitNote => kind == PurchaseKind.debitNote;

  int get linesCents => totalCents + discountCents - freightCents - vatCents;
}
