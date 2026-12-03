class PurchaseLine {
  final int factor;
  final int qtyMilli;
  final int unitCostCents;

  final String batch;
  final String itemId;
  final String itemName;
  final String unitName;

  final DateTime? expiry;

  const PurchaseLine({required this.factor, required this.qtyMilli, required this.unitCostCents, this.batch = '', required this.itemId, required this.itemName, required this.unitName, this.expiry});

  factory PurchaseLine.fromJson(Map<String, dynamic> json) => PurchaseLine(
    factor: json['factor'] as int? ?? 1,
    qtyMilli: json['qtyMilli'] as int? ?? 0,
    unitCostCents: json['unitCostCents'] as int? ?? 0,
    batch: json['batch'] as String? ?? '',
    itemId: json['itemId'] as String? ?? '',
    itemName: json['itemName'] as String? ?? '',
    unitName: json['unitName'] as String? ?? '',
    expiry: json['expiry'] == null ? null : DateTime.fromMillisecondsSinceEpoch(json['expiry'] as int),
  );

  int get baseMilli => qtyMilli * factor;
  int get totalCents => (qtyMilli * unitCostCents + 500) ~/ 1000;

  static String costKey(String itemId, String unitName) => '$itemId|$unitName';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'factor': factor,
    'qtyMilli': qtyMilli,
    'unitCostCents': unitCostCents,
    'batch': batch,
    'itemId': itemId,
    'itemName': itemName,
    'unitName': unitName,
    'expiry': expiry?.millisecondsSinceEpoch,
  };
}
