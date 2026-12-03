import 'issued_cheque_status.dart';

class IssuedCheque {
  static const int dueWindowDays = 3;

  final int amountCents;

  final String bank;
  final String id;
  final String number;
  final String supplierId;
  final String supplierName;

  final DateTime chequeDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  final IssuedChequeStatus status;

  const IssuedCheque({
    required this.amountCents,
    required this.bank,
    required this.id,
    required this.number,
    required this.supplierId,
    required this.supplierName,
    required this.chequeDate,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
  });

  bool isDueBy(DateTime day) => status.isOpen && !chequeDate.isAfter(DateTime(day.year, day.month, day.day + dueWindowDays, 23, 59, 59));
}
