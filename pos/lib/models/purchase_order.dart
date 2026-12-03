import 'purchase_line.dart';
import 'purchase_order_status.dart';

class PurchaseOrder {
  final int totalCents;

  final String id;
  final String note;
  final String number;
  final String supplierId;

  final List<PurchaseLine> lines;

  final DateTime createdAt;
  final DateTime updatedAt;

  final PurchaseOrderStatus status;

  const PurchaseOrder({required this.totalCents, required this.id, required this.note, required this.number, required this.supplierId, required this.lines, required this.createdAt, required this.updatedAt, required this.status});

  bool get isOpen => status == PurchaseOrderStatus.open;
}
