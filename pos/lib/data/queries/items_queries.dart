import '../sources/database_schema.dart';

abstract final class ItemsQueries {
  static const String catalogue = "SELECT i.*, COALESCE(SUM(CASE WHEN m.${DatabaseSchema.columnLocation} = 'godown' THEN 0 ELSE m.${DatabaseSchema.columnQtyMilli} END), 0) AS ${DatabaseSchema.columnStockMilli}, COALESCE(SUM(CASE WHEN m.${DatabaseSchema.columnLocation} = 'godown' THEN m.${DatabaseSchema.columnQtyMilli} ELSE 0 END), 0) AS godown_milli, (SELECT MIN(b.${DatabaseSchema.columnExpiryDate}) FROM ${DatabaseSchema.tableBatches} b WHERE b.${DatabaseSchema.columnItemId} = i.${DatabaseSchema.columnId} AND b.${DatabaseSchema.columnQtyMilli} > 0) AS next_expiry FROM ${DatabaseSchema.tableItems} i LEFT JOIN ${DatabaseSchema.tableStockMovements} m ON m.${DatabaseSchema.columnItemId} = i.${DatabaseSchema.columnId} GROUP BY i.${DatabaseSchema.columnId} ORDER BY i.${DatabaseSchema.columnName} COLLATE NOCASE";
}
