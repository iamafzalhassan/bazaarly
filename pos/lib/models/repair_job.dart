import 'repair_status.dart';

class RepairJob {
  final int advanceCents;
  final int estimateCents;
  final int warrantyMonths;

  final String customerName;
  final String device;
  final String fault;
  final String id;
  final String number;
  final String phone;

  final DateTime createdAt;
  final DateTime? updatedAt;

  final RepairStatus status;

  const RepairJob({
    required this.advanceCents,
    required this.estimateCents,
    this.warrantyMonths = 0,
    required this.customerName,
    required this.device,
    required this.fault,
    required this.id,
    required this.number,
    required this.phone,
    required this.createdAt,
    this.updatedAt,
    required this.status,
  });

  bool get isUnderWarranty {
    final DateTime? until = warrantyUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  int get balanceCents => estimateCents - advanceCents;

  DateTime? get warrantyUntil {
    final DateTime? collectedAt = updatedAt;
    if (status != RepairStatus.collected || warrantyMonths <= 0 || collectedAt == null) return null;
    final int lastDay = DateTime(collectedAt.year, collectedAt.month + warrantyMonths + 1, 0).day;
    return DateTime(collectedAt.year, collectedAt.month + warrantyMonths, collectedAt.day > lastDay ? lastDay : collectedAt.day);
  }

  int get refundedCents => status == RepairStatus.cancelled || status == RepairStatus.returnedUnrepaired ? (advanceCents > estimateCents ? advanceCents - estimateCents : 0) : 0;

  bool matches(String query) {
    final String needle = query.trim().toUpperCase();
    return needle.isEmpty || number.contains(needle) || customerName.contains(needle) || phone.contains(needle) || device.contains(needle);
  }
}
