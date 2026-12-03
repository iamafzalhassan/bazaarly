import '../sources/database_schema.dart';

abstract final class CustomersQueries {
  static const String accounts = "SELECT c.*, COALESCE((SELECT SUM(e.${DatabaseSchema.columnAmountCents}) FROM ${DatabaseSchema.tableCustomerEntries} e WHERE e.${DatabaseSchema.columnCustomerId} = c.${DatabaseSchema.columnId}), 0) AS balance, EXISTS (SELECT 1 FROM ${DatabaseSchema.tableCheques} q WHERE q.${DatabaseSchema.columnCustomerId} = c.${DatabaseSchema.columnId} AND (SELECT v.${DatabaseSchema.columnStatus} FROM ${DatabaseSchema.tableChequeEvents} v WHERE v.${DatabaseSchema.columnChequeId} = q.${DatabaseSchema.columnId} ORDER BY v.${DatabaseSchema.columnCreatedAt} DESC LIMIT 1) = 'bounced') AS bounced FROM ${DatabaseSchema.tableCustomers} c ORDER BY c.${DatabaseSchema.columnName} COLLATE NOCASE";
  static const String balance = 'SELECT COALESCE(SUM(${DatabaseSchema.columnAmountCents}), 0) AS balance FROM ${DatabaseSchema.tableCustomerEntries} WHERE ${DatabaseSchema.columnCustomerId} = ?';
  static const String ledger = '$_ledgerSelect WHERE e.${DatabaseSchema.columnCustomerId} = ? ORDER BY e.${DatabaseSchema.columnCreatedAt} DESC';
  static const String owingLedgers = '$_ledgerSelect WHERE e.${DatabaseSchema.columnCustomerId} IN (SELECT ${DatabaseSchema.columnCustomerId} FROM ${DatabaseSchema.tableCustomerEntries} GROUP BY ${DatabaseSchema.columnCustomerId} HAVING SUM(${DatabaseSchema.columnAmountCents}) > 0)';
  static const String _ledgerSelect = 'SELECT e.*, q.${DatabaseSchema.columnCreatedAt} AS cheque_received_at FROM ${DatabaseSchema.tableCustomerEntries} e LEFT JOIN ${DatabaseSchema.tableCheques} q ON q.${DatabaseSchema.columnId} = e.${DatabaseSchema.columnChequeId} AND e.${DatabaseSchema.columnKind} = ?';
}
