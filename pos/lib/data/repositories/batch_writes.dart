import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../sources/database_schema.dart';

class BatchWrites {
  static Future<void> consume(Transaction txn, {required int qtyMilli, required String itemId}) async {
    int remaining = qtyMilli;
    if (remaining <= 0) return;
    final List<Map<String, Object?>> batches = await txn.query(
      DatabaseSchema.tableBatches,
      columns: <String>[DatabaseSchema.columnId, DatabaseSchema.columnQtyMilli],
      orderBy: '${DatabaseSchema.columnExpiryDate}, ${DatabaseSchema.columnCreatedAt}',
      where: '${DatabaseSchema.columnItemId} = ? AND ${DatabaseSchema.columnQtyMilli} > 0',
      whereArgs: <Object>[itemId],
    );
    for (final Map<String, Object?> batch in batches) {
      if (remaining <= 0) return;
      final int available = batch[DatabaseSchema.columnQtyMilli] as int? ?? 0;
      final int taken = min(available, remaining);
      remaining -= taken;
      await txn.update(DatabaseSchema.tableBatches, <String, Object?>{DatabaseSchema.columnQtyMilli: available - taken}, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object?>[batch[DatabaseSchema.columnId]]);
    }
  }

  static Future<void> restore(Transaction txn, {required int qtyMilli, required String itemId}) async {
    if (qtyMilli <= 0) return;
    final List<Map<String, Object?>> batches = await txn.query(
      DatabaseSchema.tableBatches,
      columns: <String>[DatabaseSchema.columnId, DatabaseSchema.columnQtyMilli],
      limit: 1,
      orderBy: '${DatabaseSchema.columnExpiryDate} DESC, ${DatabaseSchema.columnCreatedAt} DESC',
      where: '${DatabaseSchema.columnItemId} = ?',
      whereArgs: <Object>[itemId],
    );
    if (batches.isEmpty) return;
    final Map<String, Object?> batch = batches.first;
    await txn.update(
      DatabaseSchema.tableBatches,
      <String, Object?>{DatabaseSchema.columnQtyMilli: (batch[DatabaseSchema.columnQtyMilli] as int? ?? 0) + qtyMilli},
      where: '${DatabaseSchema.columnId} = ?',
      whereArgs: <Object?>[batch[DatabaseSchema.columnId]],
    );
  }
}
