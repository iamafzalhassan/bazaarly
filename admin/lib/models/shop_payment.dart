class ShopPayment {
  final int amountCents;
  final int months;

  final String id;
  final String method;
  final String note;
  final String shopId;

  final DateTime createdAt;
  final DateTime paidUntil;

  const ShopPayment({required this.amountCents, required this.months, required this.id, required this.method, required this.note, required this.shopId, required this.createdAt, required this.paidUntil});

  factory ShopPayment.fromJson(Map<String, dynamic> json) => ShopPayment(
    amountCents: (json['amount_cents'] as num?)?.toInt() ?? 0,
    months: (json['months'] as num?)?.toInt() ?? 0,
    id: json['id'] as String? ?? '',
    method: json['method'] as String? ?? '',
    note: json['note'] as String? ?? '',
    shopId: json['shop_id'] as String? ?? '',
    createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
    paidUntil: DateTime.tryParse(json['paid_until'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
  );
}
