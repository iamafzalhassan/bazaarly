import '../core/extensions/number_formatting.dart';
import 'item.dart';
import 'item_unit.dart';
import 'price_tier.dart';

class CartLine {
  final bool isPriceOverridden;

  final int qtyMilli;
  final int unitPriceCents;
  final int warrantyMonths;

  final String description;
  final String note;

  final List<String> serials;

  final Item? item;

  final ItemUnit unit;

  const CartLine({required this.isPriceOverridden, required this.qtyMilli, required this.unitPriceCents, this.warrantyMonths = 0, required this.description, this.note = '', this.serials = const <String>[], this.item, required this.unit});

  factory CartLine.forItem(Item item, ItemUnit unit, PriceTier tier, int qtyMilli) => CartLine(isPriceOverridden: false, qtyMilli: qtyMilli, unitPriceCents: tier.priceOf(unit), description: item.name, item: item, unit: unit);

  factory CartLine.quickSale(String description, int amountCents) => CartLine(
    isPriceOverridden: true,
    qtyMilli: milliPerUnit,
    unitPriceCents: amountCents,
    description: description,
    unit: ItemUnit(factor: 1, minCents: 0, retailCents: amountCents, wholesaleCents: amountCents, name: 'NOS'),
  );

  factory CartLine.fromJson(Map<String, dynamic> json) => CartLine(
    isPriceOverridden: json['isPriceOverridden'] as bool? ?? false,
    qtyMilli: json['qtyMilli'] as int? ?? 0,
    unitPriceCents: json['unitPriceCents'] as int? ?? 0,
    warrantyMonths: json['warrantyMonths'] as int? ?? 0,
    description: json['description'] as String? ?? '',
    note: json['note'] as String? ?? '',
    serials: (json['serials'] as List<dynamic>? ?? <dynamic>[]).map((dynamic e) => e as String).toList(),
    item: json['item'] == null ? null : Item.fromJson(json['item'] as Map<String, dynamic>),
    unit: ItemUnit.fromJson(json['unit'] as Map<String, dynamic>? ?? <String, dynamic>{}),
  );

  bool get isQuickSale => item == null;
  bool get isVatExempt => item?.isVatExempt ?? false;

  int get amountCents => (qtyMilli * unitPriceCents + milliPerUnit ~/ 2) ~/ milliPerUnit;
  int get baseQtyMilli => qtyMilli * unit.factor;

  CartLine copyWith({bool? isPriceOverridden, int? qtyMilli, int? unitPriceCents, int? warrantyMonths, String? note, List<String>? serials, ItemUnit? unit}) => CartLine(
    isPriceOverridden: isPriceOverridden ?? this.isPriceOverridden,
    qtyMilli: qtyMilli ?? this.qtyMilli,
    unitPriceCents: unitPriceCents ?? this.unitPriceCents,
    warrantyMonths: warrantyMonths ?? this.warrantyMonths,
    description: description,
    note: note ?? this.note,
    serials: serials ?? this.serials,
    item: item,
    unit: unit ?? this.unit,
  );

  CartLine repriced(PriceTier tier) => isPriceOverridden || isQuickSale ? this : copyWith(unitPriceCents: tier.priceOf(unit));

  bool isSameAs(Item other, ItemUnit otherUnit) => item?.id == other.id && unit.name == otherUnit.name;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'isPriceOverridden': isPriceOverridden,
    'qtyMilli': qtyMilli,
    'unitPriceCents': unitPriceCents,
    'warrantyMonths': warrantyMonths,
    'description': description,
    'note': note,
    'serials': serials,
    'item': item?.toJson(),
    'unit': unit.toJson(),
  };

  @override
  String toString() => 'CartLine($description x$qtyMilli)';
}
