class DaySales {
  final int bills;
  final int returnsCents;
  final int salesCents;

  final DateTime day;

  const DaySales({required this.bills, required this.returnsCents, required this.salesCents, required this.day});

  factory DaySales.fromJson(Map<String, dynamic> json) => DaySales(
    bills: (json['bills'] as num?)?.toInt() ?? 0,
    returnsCents: (json['returns_cents'] as num?)?.toInt() ?? 0,
    salesCents: (json['sales_cents'] as num?)?.toInt() ?? 0,
    day: DateTime.tryParse(json['day'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
  );

  int get netCents => salesCents - returnsCents;
}
