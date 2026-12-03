import 'item_unit.dart';

class Item {
  final bool isArchived;
  final bool isDecimal;
  final bool isVatExempt;
  final bool tracksSerials;

  final int reorderMilli;

  final String code;
  final String groupId;
  final String id;
  final String name;

  final List<ItemUnit> units;

  const Item({this.isArchived = false, required this.isDecimal, this.isVatExempt = false, this.tracksSerials = false, this.reorderMilli = 0, required this.code, this.groupId = '', required this.id, required this.name, required this.units});

  factory Item.fromJson(Map<String, dynamic> json) => Item(
    isArchived: json['isArchived'] as bool? ?? false,
    isDecimal: json['isDecimal'] as bool? ?? false,
    isVatExempt: json['isVatExempt'] as bool? ?? false,
    tracksSerials: json['tracksSerials'] as bool? ?? false,
    reorderMilli: json['reorderMilli'] as int? ?? 0,
    code: json['code'] as String? ?? '',
    groupId: json['groupId'] as String? ?? '',
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    units: (json['units'] as List<dynamic>? ?? <dynamic>[]).map((dynamic e) => ItemUnit.fromJson(e as Map<String, dynamic>)).toList(),
  );

  bool get hasGroup => groupId.isNotEmpty;

  List<ItemUnit> get packUnits => units.skip(1).toList();

  ItemUnit get baseUnit => units.first;

  Item copyWith({bool? isArchived, bool? isVatExempt, bool? tracksSerials, String? code, String? groupId, List<ItemUnit>? units}) => Item(
    isArchived: isArchived ?? this.isArchived,
    isDecimal: isDecimal,
    isVatExempt: isVatExempt ?? this.isVatExempt,
    tracksSerials: tracksSerials ?? this.tracksSerials,
    reorderMilli: reorderMilli,
    code: code ?? this.code,
    groupId: groupId ?? this.groupId,
    id: id,
    name: name,
    units: units ?? this.units,
  );

  bool isLowAt(int stockMilli) => reorderMilli > 0 && stockMilli <= reorderMilli;

  bool matches(String query) {
    final String needle = query.trim().toUpperCase();
    return needle.isEmpty || name.contains(needle) || code.contains(needle);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'isArchived': isArchived,
    'isDecimal': isDecimal,
    'isVatExempt': isVatExempt,
    'tracksSerials': tracksSerials,
    'reorderMilli': reorderMilli,
    'code': code,
    'groupId': groupId,
    'id': id,
    'name': name,
    'units': units.map((ItemUnit unit) => unit.toJson()).toList(),
  };

  @override
  String toString() => 'Item($name)';
}
