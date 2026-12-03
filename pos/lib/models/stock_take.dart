import 'stock_location.dart';

class StockTakeLine {
  final int costCents;
  final int countedMilli;
  final int systemMilli;

  final String itemId;
  final String itemName;
  final String unitName;

  const StockTakeLine({required this.costCents, required this.countedMilli, required this.systemMilli, required this.itemId, required this.itemName, required this.unitName});

  factory StockTakeLine.fromJson(Map<String, dynamic> json) => StockTakeLine(
    costCents: json['costCents'] as int? ?? 0,
    countedMilli: json['countedMilli'] as int? ?? 0,
    systemMilli: json['systemMilli'] as int? ?? 0,
    itemId: json['itemId'] as String? ?? '',
    itemName: json['itemName'] as String? ?? '',
    unitName: json['unitName'] as String? ?? '',
  );

  int get differenceMilli => countedMilli - systemMilli;
  int get valueCents => differenceMilli * costCents ~/ 1000;

  Map<String, dynamic> toJson() => <String, dynamic>{'costCents': costCents, 'countedMilli': countedMilli, 'systemMilli': systemMilli, 'itemId': itemId, 'itemName': itemName, 'unitName': unitName};
}

class StockTake {
  final int valueCents;

  final String id;
  final String number;
  final String staffName;

  final List<StockTakeLine> lines;

  final DateTime createdAt;

  final StockLocation location;

  const StockTake({required this.valueCents, required this.id, required this.number, required this.staffName, required this.lines, required this.createdAt, required this.location});

  int get differentCount => lines.where((StockTakeLine line) => line.differenceMilli != 0).length;
}
