import '../sources/database_schema.dart';

abstract final class SuppliersQueries {
  static const String accounts = 'SELECT s.*, COALESCE((SELECT SUM(e.${DatabaseSchema.columnAmountCents}) FROM ${DatabaseSchema.tableSupplierEntries} e WHERE e.${DatabaseSchema.columnSupplierId} = s.${DatabaseSchema.columnId}), 0) AS balance FROM ${DatabaseSchema.tableSuppliers} s ORDER BY s.${DatabaseSchema.columnName} COLLATE NOCASE';
}
