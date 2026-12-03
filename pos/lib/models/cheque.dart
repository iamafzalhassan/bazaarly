import 'cheque_status.dart';

class Cheque {
  final int amountCents;

  final String bank;
  final String customerName;
  final String id;
  final String number;
  final String? customerId;

  final DateTime chequeDate;
  final DateTime createdAt;

  final ChequeStatus status;

  const Cheque({required this.amountCents, required this.bank, required this.customerName, required this.id, required this.number, this.customerId, required this.chequeDate, required this.createdAt, required this.status});

  bool isDueBy(DateTime day) => status == ChequeStatus.holding && !chequeDate.isAfter(DateTime(day.year, day.month, day.day, 23, 59, 59));
}
