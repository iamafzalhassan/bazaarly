class RepairPart {
  final int costCents;
  final int qtyMilli;
  final int unitPriceCents;

  final String description;
  final String id;
  final String? itemId;

  final DateTime createdAt;

  const RepairPart({required this.costCents, required this.qtyMilli, required this.unitPriceCents, required this.description, required this.id, this.itemId, required this.createdAt});

  int get amountCents => (qtyMilli * unitPriceCents + 500) ~/ 1000;
}
