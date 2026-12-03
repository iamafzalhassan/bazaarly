import '../sources/database_schema.dart';

abstract final class DayQueries {
  static const String expenses = 'SELECT COALESCE(SUM(${DatabaseSchema.columnAmountCents}), 0) AS total FROM ${DatabaseSchema.tableExpenses} WHERE $range';
  static const String latestClose = 'SELECT MAX(${DatabaseSchema.columnCreatedAt}) AS top FROM ${DatabaseSchema.tableDayCloses} WHERE ${DatabaseSchema.columnDay} = ?';
  static const String methods = 'SELECT ${DatabaseSchema.columnMethod}, COALESCE(SUM(${DatabaseSchema.columnAmountCents}), 0) AS total FROM ${DatabaseSchema.tablePayments} WHERE $range GROUP BY ${DatabaseSchema.columnMethod}';
  static const String movements = 'SELECT ${DatabaseSchema.columnKind}, COALESCE(SUM(${DatabaseSchema.columnAmountCents}), 0) AS total FROM ${DatabaseSchema.tableCashMovements} WHERE $range GROUP BY ${DatabaseSchema.columnKind}';
  static const String range = '${DatabaseSchema.columnCreatedAt} >= ? AND ${DatabaseSchema.columnCreatedAt} < ?';
  static const String sales = 'SELECT ${DatabaseSchema.columnKind}, COUNT(*) AS bills, COALESCE(SUM(${DatabaseSchema.columnTotalCents}), 0) AS total FROM ${DatabaseSchema.tableSales} WHERE $range GROUP BY ${DatabaseSchema.columnKind}';
  static const String salesAfterClose = 'SELECT COUNT(*) AS bills FROM ${DatabaseSchema.tableSales} WHERE ${DatabaseSchema.columnCreatedAt} > ? AND ${DatabaseSchema.columnCreatedAt} < ? AND ${DatabaseSchema.columnKind} = ?';
  static const String supplierCash = "SELECT COALESCE(SUM(-${DatabaseSchema.columnAmountCents}), 0) AS total FROM ${DatabaseSchema.tableSupplierEntries} WHERE $range AND ${DatabaseSchema.columnKind} = ? AND ${DatabaseSchema.columnNote} LIKE 'CASH%'";
}
