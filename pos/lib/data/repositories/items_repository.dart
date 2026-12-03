import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../models/catalogue_entry.dart';
import '../../models/item.dart';
import '../../models/item_unit.dart';
import '../../models/stock_location.dart';
import '../../models/stock_reason.dart';
import '../../models/stock_take.dart';
import '../queries/items_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';

class ItemsRepository {
  static final DateFormat _stockTakeFormat = DateFormat('yyMMdd-HHmmss');

  final SqfliteSource _source;

  final Uuid _uuid = const Uuid();

  ItemsRepository(this._source);

  String newId() => _uuid.v4();

  Future<List<CatalogueEntry>> readCatalogue() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(ItemsQueries.catalogue);
    return rows.map(_toEntry).toList();
  }

  Future<void> save(Item item, {int openingStockMilli = 0}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) => _write(txn, item, now, openingStockMilli: openingStockMilli));
  }

  Future<void> saveAll(List<({int adjustmentMilli, int openingStockMilli, Item item})> rows) async {
    if (rows.isEmpty) return;
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      for (final ({int adjustmentMilli, int openingStockMilli, Item item}) row in rows) {
        await _write(txn, row.item, now, openingStockMilli: row.openingStockMilli);
        if (row.adjustmentMilli != 0) await txn.insert(DatabaseSchema.tableStockMovements, _movement(row.item.id, row.adjustmentMilli, StockReason.adjustment, now));
      }
    });
  }

  Future<void> saveCodes(List<Item> items) => _updateEach(items, (Item item) => <String, Object?>{DatabaseSchema.columnCode: item.code});

  Future<void> saveUnits(List<Item> items) => _updateEach(items, (Item item) => <String, Object?>{DatabaseSchema.columnUnits: jsonEncode(item.units.map((ItemUnit unit) => unit.toJson()).toList())});

  Future<void> moveStock(String itemId, int qtyMilli, StockReason reason, {StockLocation location = StockLocation.shop}) async {
    final Database db = await _source.open();
    await db.insert(DatabaseSchema.tableStockMovements, _movement(itemId, qtyMilli, reason, DateTime.now().millisecondsSinceEpoch, location: location));
  }

  Future<void> transfer(String itemId, int qtyMilli, {required StockLocation from, required StockLocation to}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      await txn.insert(DatabaseSchema.tableStockMovements, _movement(itemId, -qtyMilli, StockReason.transfer, now, location: from));
      await txn.insert(DatabaseSchema.tableStockMovements, _movement(itemId, qtyMilli, StockReason.transfer, now, location: to));
    });
  }

  Future<StockTake> saveStockTake({required String deviceLetter, required List<StockTakeLine> lines, required StockLocation location, required String staffName}) async {
    final Database db = await _source.open();
    final DateTime now = DateTime.now();
    final int createdAt = now.millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      for (final StockTakeLine line in lines) {
        if (line.differenceMilli != 0) await txn.insert(DatabaseSchema.tableStockMovements, _movement(line.itemId, line.differenceMilli, StockReason.stockTake, createdAt, location: location));
      }
      await txn.insert(DatabaseSchema.tableStockTakes, <String, Object?>{
        DatabaseSchema.columnAmountCents: lines.fold<int>(0, (int sum, StockTakeLine line) => sum + line.valueCents),
        DatabaseSchema.columnCreatedAt: createdAt,
        DatabaseSchema.columnId: _uuid.v4(),
        DatabaseSchema.columnLocation: location.name,
        DatabaseSchema.columnNumber: 'ST-$deviceLetter-${_stockTakeFormat.format(now)}',
        DatabaseSchema.columnPayload: jsonEncode(lines.map((StockTakeLine line) => line.toJson()).toList()),
        DatabaseSchema.columnStaffName: staffName,
      });
    });
    return (await readStockTakes(limit: 1)).first;
  }

  Future<List<StockTake>> readStockTakes({int limit = 50}) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableStockTakes, limit: limit, orderBy: '${DatabaseSchema.columnCreatedAt} DESC');
    return rows
        .map(
          (Map<String, Object?> row) => StockTake(
            valueCents: row[DatabaseSchema.columnAmountCents] as int? ?? 0,
            id: row[DatabaseSchema.columnId] as String,
            number: row[DatabaseSchema.columnNumber] as String? ?? '',
            staffName: row[DatabaseSchema.columnStaffName] as String? ?? '',
            lines: (jsonDecode(row[DatabaseSchema.columnPayload] as String? ?? '[]') as List<dynamic>).map((dynamic json) => StockTakeLine.fromJson(json as Map<String, dynamic>)).toList(),
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            location: row[DatabaseSchema.columnLocation] == StockLocation.godown.name ? StockLocation.godown : StockLocation.shop,
          ),
        )
        .toList();
  }

  Future<void> _write(Transaction txn, Item item, int now, {required int openingStockMilli}) async {
    final Map<String, Object?> values = <String, Object?>{
      DatabaseSchema.columnCode: item.code,
      DatabaseSchema.columnGroupId: item.groupId,
      DatabaseSchema.columnIsArchived: item.isArchived ? 1 : 0,
      DatabaseSchema.columnIsDecimal: item.isDecimal ? 1 : 0,
      DatabaseSchema.columnIsVatExempt: item.isVatExempt ? 1 : 0,
      DatabaseSchema.columnTracksSerials: item.tracksSerials ? 1 : 0,
      DatabaseSchema.columnName: item.name,
      DatabaseSchema.columnReorderMilli: item.reorderMilli,
      DatabaseSchema.columnUnits: jsonEncode(item.units.map((ItemUnit unit) => unit.toJson()).toList()),
      DatabaseSchema.columnUpdatedAt: now,
    };
    final int updated = await txn.update(DatabaseSchema.tableItems, values, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[item.id]);
    if (updated == 0) await txn.insert(DatabaseSchema.tableItems, <String, Object?>{...values, DatabaseSchema.columnCreatedAt: now, DatabaseSchema.columnId: item.id});
    if (openingStockMilli != 0) await txn.insert(DatabaseSchema.tableStockMovements, _movement(item.id, openingStockMilli, StockReason.opening, now));
  }

  Future<void> _updateEach(List<Item> items, Map<String, Object?> Function(Item item) valuesOf) async {
    if (items.isEmpty) return;
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      final Batch batch = txn.batch();
      for (final Item item in items) {
        batch.update(DatabaseSchema.tableItems, <String, Object?>{...valuesOf(item), DatabaseSchema.columnUpdatedAt: now}, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[item.id]);
      }
      await batch.commit(noResult: true);
    });
  }

  CatalogueEntry _toEntry(Map<String, Object?> row) => CatalogueEntry(
    godownMilli: row['godown_milli'] as int? ?? 0,
    stockMilli: row[DatabaseSchema.columnStockMilli] as int? ?? 0,
    nextExpiry: row['next_expiry'] == null ? null : DateTime.fromMillisecondsSinceEpoch(row['next_expiry'] as int),
    item: Item(
      isArchived: row[DatabaseSchema.columnIsArchived] == 1,
      isDecimal: row[DatabaseSchema.columnIsDecimal] == 1,
      isVatExempt: row[DatabaseSchema.columnIsVatExempt] == 1,
      tracksSerials: row[DatabaseSchema.columnTracksSerials] == 1,
      reorderMilli: row[DatabaseSchema.columnReorderMilli] as int? ?? 0,
      code: row[DatabaseSchema.columnCode] as String? ?? '',
      groupId: row[DatabaseSchema.columnGroupId] as String? ?? '',
      id: row[DatabaseSchema.columnId] as String,
      name: row[DatabaseSchema.columnName] as String? ?? '',
      units: (jsonDecode(row[DatabaseSchema.columnUnits] as String? ?? '[]') as List<dynamic>).map((dynamic e) => ItemUnit.fromJson(e as Map<String, dynamic>)).toList(),
    ),
  );

  Map<String, Object?> _movement(String itemId, int qtyMilli, StockReason reason, int createdAt, {StockLocation location = StockLocation.shop}) => <String, Object?>{
    DatabaseSchema.columnCreatedAt: createdAt,
    DatabaseSchema.columnId: _uuid.v4(),
    DatabaseSchema.columnItemId: itemId,
    DatabaseSchema.columnLocation: location.name,
    DatabaseSchema.columnQtyMilli: qtyMilli,
    DatabaseSchema.columnReason: reason.name,
  };
}
