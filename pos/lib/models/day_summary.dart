import 'payment_method.dart';

class DaySummary {
  final int billCount;
  final int cashCountedCents;
  final int cashInCents;
  final int cashOutCents;
  final int cashUpExpectedCents;
  final int expensesCents;
  final int floatCents;
  final int returnsCents;
  final int salesCents;
  final int supplierCashCents;

  final Map<PaymentMethod, int> byMethod;

  final DateTime day;
  final DateTime? cashUpAt;

  const DaySummary({
    required this.billCount,
    required this.cashCountedCents,
    this.cashInCents = 0,
    this.cashOutCents = 0,
    this.cashUpExpectedCents = 0,
    required this.expensesCents,
    this.floatCents = 0,
    required this.returnsCents,
    required this.salesCents,
    this.supplierCashCents = 0,
    required this.byMethod,
    required this.day,
    this.cashUpAt,
  });

  factory DaySummary.fromJson(Map<String, dynamic> json) => DaySummary(
    billCount: json['billCount'] as int? ?? 0,
    cashCountedCents: json['cashCountedCents'] as int? ?? 0,
    cashInCents: json['cashInCents'] as int? ?? 0,
    cashOutCents: json['cashOutCents'] as int? ?? 0,
    cashUpExpectedCents: json['cashUpExpectedCents'] as int? ?? 0,
    expensesCents: json['expensesCents'] as int? ?? 0,
    floatCents: json['floatCents'] as int? ?? 0,
    returnsCents: json['returnsCents'] as int? ?? 0,
    salesCents: json['salesCents'] as int? ?? 0,
    supplierCashCents: json['supplierCashCents'] as int? ?? 0,
    byMethod: <PaymentMethod, int>{for (final MapEntry<String, dynamic> entry in (json['byMethod'] as Map<String, dynamic>? ?? <String, dynamic>{}).entries) PaymentMethod.fromName(entry.key): entry.value as int? ?? 0},
    day: DateTime.fromMillisecondsSinceEpoch(json['day'] as int? ?? 0),
    cashUpAt: json['cashUpAt'] == null ? null : DateTime.fromMillisecondsSinceEpoch(json['cashUpAt'] as int),
  );

  int get cashUpDifferenceCents => cashCountedCents - cashUpExpectedCents;
  int get expectedCashCents => (byMethod[PaymentMethod.cash] ?? 0) + floatCents + cashInCents - cashOutCents - expensesCents - supplierCashCents;
  int get netSalesCents => salesCents - returnsCents;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'billCount': billCount,
    'cashCountedCents': cashCountedCents,
    'cashInCents': cashInCents,
    'cashOutCents': cashOutCents,
    'cashUpExpectedCents': cashUpExpectedCents,
    'expensesCents': expensesCents,
    'floatCents': floatCents,
    'returnsCents': returnsCents,
    'salesCents': salesCents,
    'supplierCashCents': supplierCashCents,
    'byMethod': <String, int>{for (final MapEntry<PaymentMethod, int> entry in byMethod.entries) entry.key.name: entry.value},
    'day': day.millisecondsSinceEpoch,
    'cashUpAt': cashUpAt?.millisecondsSinceEpoch,
  };
}
