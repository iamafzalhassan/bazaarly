import 'database_schema.dart';

abstract final class SyncSchema {
  static const String columnOp = 'op';
  static const String columnRowId = 'row_id';
  static const String columnSeq = 'seq';
  static const String columnTableName = 'table_name';
  static const String opDelete = 'delete';
  static const String opUpsert = 'upsert';
  static const String tableOutbox = 'sync_outbox';
  static const String tableState = 'sync_state';

  static const List<String> syncedTables = <String>[
    DatabaseSchema.tableItems,
    DatabaseSchema.tableStockMovements,
    DatabaseSchema.tableBatches,
    DatabaseSchema.tableCustomers,
    DatabaseSchema.tableCustomerEntries,
    DatabaseSchema.tableSuppliers,
    DatabaseSchema.tableSupplierEntries,
    DatabaseSchema.tableSales,
    DatabaseSchema.tableSaleLines,
    DatabaseSchema.tablePayments,
    DatabaseSchema.tableCheques,
    DatabaseSchema.tableChequeEvents,
    DatabaseSchema.tableHeldBills,
    DatabaseSchema.tableExpenses,
    DatabaseSchema.tableCashUps,
    DatabaseSchema.tableStaff,
    DatabaseSchema.tableActivity,
    DatabaseSchema.tableRepairs,
  ];

  static const String _outboxColumns = '$tableOutbox ($columnTableName, $columnRowId, $columnOp)';
  static const String _quiet = 'WHEN (SELECT is_applying FROM $tableState) = 0';

  static List<String> get outboxStatements => <String>[
    for (final String table in syncedTables) ...<String>['DROP TRIGGER IF EXISTS sync_${table}_insert', 'DROP TRIGGER IF EXISTS sync_${table}_update', 'DROP TRIGGER IF EXISTS sync_${table}_delete'],
    'CREATE TABLE sync_outbox_next ($columnSeq INTEGER PRIMARY KEY AUTOINCREMENT, $columnTableName TEXT NOT NULL, $columnRowId TEXT NOT NULL, $columnOp TEXT NOT NULL, UNIQUE ($columnTableName, $columnRowId))',
    'INSERT INTO sync_outbox_next ($columnTableName, $columnRowId, $columnOp) SELECT $columnTableName, $columnRowId, $columnOp FROM $tableOutbox',
    'DROP TABLE $tableOutbox',
    'ALTER TABLE sync_outbox_next RENAME TO $tableOutbox',
    for (final String table in syncedTables) ...<String>[
      'CREATE TRIGGER sync_${table}_insert AFTER INSERT ON $table $_quiet BEGIN INSERT OR REPLACE INTO $_outboxColumns VALUES (\'$table\', NEW.${DatabaseSchema.columnId}, \'$opUpsert\'); END',
      'CREATE TRIGGER sync_${table}_update AFTER UPDATE ON $table $_quiet BEGIN INSERT OR REPLACE INTO $_outboxColumns VALUES (\'$table\', NEW.${DatabaseSchema.columnId}, \'$opUpsert\'); END',
      'CREATE TRIGGER sync_${table}_delete AFTER DELETE ON $table $_quiet BEGIN INSERT OR REPLACE INTO $_outboxColumns VALUES (\'$table\', OLD.${DatabaseSchema.columnId}, \'$opDelete\'); END',
    ],
  ];

  static List<String> get allSyncedTables => <String>[
    ...syncedTables,
    DatabaseSchema.tableCashMovements,
    DatabaseSchema.tableSerials,
    DatabaseSchema.tableQuotes,
    DatabaseSchema.tablePurchases,
    DatabaseSchema.tablePurchaseLines,
    DatabaseSchema.tableIssuedCheques,
    DatabaseSchema.tableConsignments,
    DatabaseSchema.tableIssuedChequeEvents,
    DatabaseSchema.tableDayCloses,
    DatabaseSchema.tablePurchaseOrders,
    DatabaseSchema.tableStockTakes,
    DatabaseSchema.tableRepairParts,
  ];

  static List<String> triggersFor(String table) => <String>[
    'CREATE TRIGGER sync_${table}_insert AFTER INSERT ON $table $_quiet BEGIN INSERT OR REPLACE INTO $_outboxColumns VALUES (\'$table\', NEW.${DatabaseSchema.columnId}, \'$opUpsert\'); END',
    'CREATE TRIGGER sync_${table}_update AFTER UPDATE ON $table $_quiet BEGIN INSERT OR REPLACE INTO $_outboxColumns VALUES (\'$table\', NEW.${DatabaseSchema.columnId}, \'$opUpsert\'); END',
    'CREATE TRIGGER sync_${table}_delete AFTER DELETE ON $table $_quiet BEGIN INSERT OR REPLACE INTO $_outboxColumns VALUES (\'$table\', OLD.${DatabaseSchema.columnId}, \'$opDelete\'); END',
  ];

  static List<String> get statements => <String>[
    'CREATE TABLE $tableOutbox ($columnTableName TEXT NOT NULL, $columnRowId TEXT NOT NULL, $columnOp TEXT NOT NULL, PRIMARY KEY ($columnTableName, $columnRowId))',
    'CREATE TABLE $tableState (is_applying INTEGER NOT NULL)',
    'INSERT INTO $tableState (is_applying) VALUES (0)',
    for (final String table in syncedTables) ...<String>[
      'CREATE TRIGGER sync_${table}_insert AFTER INSERT ON $table $_quiet BEGIN INSERT OR REPLACE INTO $tableOutbox VALUES (\'$table\', NEW.${DatabaseSchema.columnId}, \'$opUpsert\'); END',
      'CREATE TRIGGER sync_${table}_update AFTER UPDATE ON $table $_quiet BEGIN INSERT OR REPLACE INTO $tableOutbox VALUES (\'$table\', NEW.${DatabaseSchema.columnId}, \'$opUpsert\'); END',
      'CREATE TRIGGER sync_${table}_delete AFTER DELETE ON $table $_quiet BEGIN INSERT OR REPLACE INTO $tableOutbox VALUES (\'$table\', OLD.${DatabaseSchema.columnId}, \'$opDelete\'); END',
      'INSERT OR REPLACE INTO $tableOutbox SELECT \'$table\', ${DatabaseSchema.columnId}, \'$opUpsert\' FROM $table',
    ],
  ];
}
