import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/item_unit.dart';
import '../sources/database_schema.dart';
import 'suppliers_repository.dart';

abstract final class CostWrites {
  static Future<void> average(Transaction txn, {required int createdAt, required int landedUnitCents, required int receivedBaseMilli, required String itemId, required String unitName}) async {
    if (landedUnitCents <= 0) return;
    final List<Map<String, Object?>> rows = await txn.query(DatabaseSchema.tableItems, columns: <String>[DatabaseSchema.columnUnits], limit: 1, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[itemId]);
    if (rows.isEmpty) return;
    final List<ItemUnit> units = (jsonDecode(rows.first[DatabaseSchema.columnUnits] as String? ?? '[]') as List<dynamic>).map((dynamic json) => ItemUnit.fromJson(json as Map<String, dynamic>)).toList();
    final ItemUnit? unit = units.where((ItemUnit current) => current.name == unitName).firstOrNull;
    if (unit == null) return;
    final List<Map<String, Object?>> stock = await txn.rawQuery('SELECT COALESCE(SUM(${DatabaseSchema.columnQtyMilli}), 0) AS stock FROM ${DatabaseSchema.tableStockMovements} WHERE ${DatabaseSchema.columnItemId} = ?', <Object>[itemId]);
    final int existingBaseMilli = (stock.first['stock'] as int? ?? 0) - receivedBaseMilli;
    final int averagedCents = existingBaseMilli <= 0 || unit.costCents <= 0 || receivedBaseMilli <= 0
        ? landedUnitCents
        : ((existingBaseMilli * unit.costCents + receivedBaseMilli * landedUnitCents) * 2 + existingBaseMilli + receivedBaseMilli) ~/ ((existingBaseMilli + receivedBaseMilli) * 2);
    await txn.update(
      DatabaseSchema.tableItems,
      <String, Object?>{DatabaseSchema.columnUnits: jsonEncode(SuppliersRepository.costedUnits(units, unit, averagedCents).map((ItemUnit current) => current.toJson()).toList()), DatabaseSchema.columnUpdatedAt: createdAt},
      where: '${DatabaseSchema.columnId} = ?',
      whereArgs: <Object>[itemId],
    );
  }
}
