import 'sync_schema.dart';

abstract final class DatabaseSchema {
  static const int version = 16;

  static const String columnAmountCents = 'amount_cents';
  static const String columnBatch = 'batch';
  static const String columnAction = 'action';
  static const String columnAddress = 'address';
  static const String columnAdvanceCents = 'advance_cents';
  static const String columnBank = 'bank';
  static const String columnCategory = 'category';
  static const String columnChangeCents = 'change_cents';
  static const String columnChequeDate = 'cheque_date';
  static const String columnChequeId = 'cheque_id';
  static const String columnCode = 'code';
  static const String columnCostCents = 'cost_cents';
  static const String columnCountedCents = 'counted_cents';
  static const String columnCreatedAt = 'created_at';
  static const String columnCreditLimitCents = 'credit_limit_cents';
  static const String columnCustomerId = 'customer_id';
  static const String columnCustomerName = 'customer_name';
  static const String columnDay = 'day';
  static const String columnDescription = 'description';
  static const String columnDetail = 'detail';
  static const String columnDiscountCents = 'discount_cents';
  static const String columnExpectedCents = 'expected_cents';
  static const String columnExpiryDate = 'expiry_date';
  static const String columnExpiresAt = 'expires_at';
  static const String columnFactor = 'factor';
  static const String columnFreightCents = 'freight_cents';
  static const String columnGroupId = 'group_id';
  static const String columnId = 'id';
  static const String columnInvoiceNo = 'invoice_no';
  static const String columnIsActive = 'is_active';
  static const String columnIsArchived = 'is_archived';
  static const String columnIsDecimal = 'is_decimal';
  static const String columnIsVatExempt = 'is_vat_exempt';
  static const String columnItemId = 'item_id';
  static const String columnKind = 'kind';
  static const String columnLabel = 'label';
  static const String columnLineNo = 'line_no';
  static const String columnLocation = 'location';
  static const String columnMethod = 'method';
  static const String columnName = 'name';
  static const String columnNote = 'note';
  static const String columnNumber = 'number';
  static const String columnOriginalSaleId = 'original_sale_id';
  static const String columnPayload = 'payload';
  static const String columnPhone = 'phone';
  static const String columnPinHash = 'pin_hash';
  static const String columnPurchaseId = 'purchase_id';
  static const String columnQtyMilli = 'qty_milli';
  static const String columnReason = 'reason';
  static const String columnReference = 'reference';
  static const String columnReorderMilli = 'reorder_milli';
  static const String columnRepairId = 'repair_id';
  static const String columnRole = 'role';
  static const String columnSaleId = 'sale_id';
  static const String columnSerial = 'serial';
  static const String columnStaffName = 'staff_name';
  static const String columnStatus = 'status';
  static const String columnStockMilli = 'stock_milli';
  static const String columnSubtotalCents = 'subtotal_cents';
  static const String columnSupplierId = 'supplier_id';
  static const String columnTenderedCents = 'tendered_cents';
  static const String columnTier = 'tier';
  static const String columnTotalCents = 'total_cents';
  static const String columnTracksSerials = 'tracks_serials';
  static const String columnUnitCostCents = 'unit_cost_cents';
  static const String columnUnitName = 'unit_name';
  static const String columnUnitPriceCents = 'unit_price_cents';
  static const String columnUnits = 'units';
  static const String columnUpdatedAt = 'updated_at';
  static const String columnVatCents = 'vat_cents';
  static const String columnWarrantyMonths = 'warranty_months';
  static const String tableActivity = 'activity_log';
  static const String tableBatches = 'batches';
  static const String tableCashMovements = 'cash_movements';
  static const String tableCashUps = 'cash_ups';
  static const String tableChequeEvents = 'cheque_events';
  static const String tableCheques = 'cheques';
  static const String tableConsignments = 'consignments';
  static const String tableCustomerEntries = 'customer_entries';
  static const String tableCustomers = 'customers';
  static const String tableDayCloses = 'day_closes';
  static const String tableExpenses = 'expenses';
  static const String tableHeldBills = 'held_bills';
  static const String tableIssuedChequeEvents = 'issued_cheque_events';
  static const String tableIssuedCheques = 'issued_cheques';
  static const String tableItems = 'items';
  static const String tablePayments = 'payments';
  static const String tablePurchaseLines = 'purchase_lines';
  static const String tablePurchaseOrders = 'purchase_orders';
  static const String tablePurchases = 'purchases';
  static const String tableQuotes = 'quotes';
  static const String tableRepairParts = 'repair_parts';
  static const String tableRepairs = 'repairs';
  static const String tableSaleLines = 'sale_lines';
  static const String tableSales = 'sales';
  static const String tableSerials = 'serials';
  static const String tableStaff = 'staff';
  static const String tableStockMovements = 'stock_movements';
  static const String tableStockTakes = 'stock_takes';
  static const String tableSupplierEntries = 'supplier_entries';
  static const String tableSuppliers = 'suppliers';

  static const List<String> batchStatements = <String>[
    'CREATE TABLE $tableBatches ($columnId TEXT PRIMARY KEY, $columnItemId TEXT NOT NULL REFERENCES $tableItems($columnId), $columnBatch TEXT NOT NULL, $columnExpiryDate INTEGER NOT NULL, $columnQtyMilli INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE INDEX idx_${tableBatches}_$columnItemId ON $tableBatches($columnItemId)',
  ];
  static const List<String> catalogueStatements = <String>[
    'CREATE TABLE $tableItems ($columnId TEXT PRIMARY KEY, $columnName TEXT NOT NULL, $columnCode TEXT NOT NULL, $columnIsDecimal INTEGER NOT NULL, $columnUnits TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL, $columnUpdatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableStockMovements ($columnId TEXT PRIMARY KEY, $columnItemId TEXT NOT NULL REFERENCES $tableItems($columnId), $columnQtyMilli INTEGER NOT NULL, $columnReason TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE INDEX idx_${tableStockMovements}_$columnItemId ON $tableStockMovements($columnItemId)',
  ];
  static const List<String> indexStatements = <String>[
    'DROP INDEX IF EXISTS idx_${tableBatches}_$columnItemId',
    'CREATE INDEX idx_${tableBatches}_${columnItemId}_$columnCreatedAt ON $tableBatches($columnItemId, $columnCreatedAt)',
    'DROP INDEX IF EXISTS idx_${tableChequeEvents}_$columnChequeId',
    'CREATE INDEX idx_${tableChequeEvents}_${columnChequeId}_$columnCreatedAt ON $tableChequeEvents($columnChequeId, $columnCreatedAt)',
    'CREATE INDEX idx_${tableCheques}_$columnCustomerId ON $tableCheques($columnCustomerId)',
    'DROP INDEX IF EXISTS idx_${tableCustomerEntries}_$columnCustomerId',
    'CREATE INDEX idx_${tableCustomerEntries}_${columnCustomerId}_$columnCreatedAt ON $tableCustomerEntries($columnCustomerId, $columnCreatedAt)',
    'DROP INDEX IF EXISTS idx_${tableSupplierEntries}_$columnSupplierId',
    'CREATE INDEX idx_${tableSupplierEntries}_${columnSupplierId}_$columnCreatedAt ON $tableSupplierEntries($columnSupplierId, $columnCreatedAt)',
    'CREATE INDEX idx_${tableSales}_$columnOriginalSaleId ON $tableSales($columnOriginalSaleId)',
    'CREATE INDEX idx_${tableExpenses}_$columnCreatedAt ON $tableExpenses($columnCreatedAt)',
    'CREATE INDEX idx_${tableCashUps}_$columnCreatedAt ON $tableCashUps($columnCreatedAt)',
    'CREATE INDEX idx_${tableRepairs}_$columnCreatedAt ON $tableRepairs($columnCreatedAt)',
  ];
  static const List<String> ledgerStatements = <String>[
    'CREATE TABLE $tableCustomers ($columnId TEXT PRIMARY KEY, $columnName TEXT NOT NULL, $columnPhone TEXT NOT NULL, $columnTier TEXT NOT NULL, $columnCreditLimitCents INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL, $columnUpdatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableCustomerEntries ($columnId TEXT PRIMARY KEY, $columnCustomerId TEXT NOT NULL REFERENCES $tableCustomers($columnId), $columnKind TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnNote TEXT NOT NULL, $columnSaleId TEXT, $columnChequeId TEXT, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE INDEX idx_${tableCustomerEntries}_$columnCustomerId ON $tableCustomerEntries($columnCustomerId)',
    'ALTER TABLE $tableSales ADD COLUMN $columnCustomerId TEXT',
    "ALTER TABLE $tableSales ADD COLUMN $columnCustomerName TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE $tableSales ADD COLUMN $columnKind TEXT NOT NULL DEFAULT 'sale'",
    'ALTER TABLE $tableSales ADD COLUMN $columnOriginalSaleId TEXT',
    'CREATE INDEX idx_${tableSales}_$columnCreatedAt ON $tableSales($columnCreatedAt)',
    'CREATE TABLE payments_next ($columnId TEXT PRIMARY KEY, $columnSaleId TEXT REFERENCES $tableSales($columnId), $columnCustomerId TEXT, $columnMethod TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, '
        "$columnReference TEXT NOT NULL DEFAULT '', "
        '$columnCreatedAt INTEGER NOT NULL)',
    'INSERT INTO payments_next ($columnId, $columnSaleId, $columnMethod, $columnAmountCents, $columnCreatedAt) SELECT $columnId, $columnSaleId, $columnMethod, $columnAmountCents, $columnCreatedAt FROM $tablePayments',
    'DROP TABLE $tablePayments',
    'ALTER TABLE payments_next RENAME TO $tablePayments',
    'CREATE INDEX idx_${tablePayments}_$columnSaleId ON $tablePayments($columnSaleId)',
    'CREATE INDEX idx_${tablePayments}_$columnCreatedAt ON $tablePayments($columnCreatedAt)',
    'CREATE TABLE $tableCheques ($columnId TEXT PRIMARY KEY, $columnCustomerId TEXT, $columnCustomerName TEXT NOT NULL, $columnNumber TEXT NOT NULL, $columnBank TEXT NOT NULL, $columnChequeDate INTEGER NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnSaleId TEXT, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableChequeEvents ($columnId TEXT PRIMARY KEY, $columnChequeId TEXT NOT NULL REFERENCES $tableCheques($columnId), $columnStatus TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE INDEX idx_${tableChequeEvents}_$columnChequeId ON $tableChequeEvents($columnChequeId)',
    'CREATE TABLE $tableHeldBills ($columnId TEXT PRIMARY KEY, $columnLabel TEXT NOT NULL, $columnPayload TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableExpenses ($columnId TEXT PRIMARY KEY, $columnCategory TEXT NOT NULL, $columnNote TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableCashUps ($columnId TEXT PRIMARY KEY, $columnExpectedCents INTEGER NOT NULL, $columnCountedCents INTEGER NOT NULL, $columnNote TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
  ];
  static const List<String> noteStatements = <String>["ALTER TABLE $tableSaleLines ADD COLUMN $columnNote TEXT NOT NULL DEFAULT ''", "ALTER TABLE $tableSales ADD COLUMN $columnNote TEXT NOT NULL DEFAULT ''"];
  static const List<String> salesStatements = <String>[
    'CREATE TABLE $tableSales ($columnId TEXT PRIMARY KEY, $columnNumber TEXT NOT NULL UNIQUE, $columnTier TEXT NOT NULL, $columnSubtotalCents INTEGER NOT NULL, $columnDiscountCents INTEGER NOT NULL, $columnTotalCents INTEGER NOT NULL, $columnTenderedCents INTEGER NOT NULL, $columnChangeCents INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableSaleLines ($columnId TEXT PRIMARY KEY, $columnSaleId TEXT NOT NULL REFERENCES $tableSales($columnId), $columnLineNo INTEGER NOT NULL, $columnItemId TEXT REFERENCES $tableItems($columnId), $columnDescription TEXT NOT NULL, $columnUnitName TEXT NOT NULL, $columnFactor INTEGER NOT NULL, $columnQtyMilli INTEGER NOT NULL, $columnUnitPriceCents INTEGER NOT NULL, $columnAmountCents INTEGER NOT NULL)',
    'CREATE TABLE $tablePayments ($columnId TEXT PRIMARY KEY, $columnSaleId TEXT NOT NULL REFERENCES $tableSales($columnId), $columnMethod TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE INDEX idx_${tableSaleLines}_$columnSaleId ON $tableSaleLines($columnSaleId)',
    'CREATE INDEX idx_${tablePayments}_$columnSaleId ON $tablePayments($columnSaleId)',
  ];
  static const List<String> staffStatements = <String>[
    'ALTER TABLE $tableItems ADD COLUMN $columnReorderMilli INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE $tableItems ADD COLUMN $columnIsArchived INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE $tableCustomers ADD COLUMN $columnIsArchived INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE $tableSaleLines ADD COLUMN $columnCostCents INTEGER NOT NULL DEFAULT 0',
    "ALTER TABLE $tableSales ADD COLUMN $columnStaffName TEXT NOT NULL DEFAULT ''",
    'CREATE TABLE $tableStaff ($columnId TEXT PRIMARY KEY, $columnName TEXT NOT NULL, $columnRole TEXT NOT NULL, $columnPinHash TEXT NOT NULL, $columnIsActive INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableActivity ($columnId TEXT PRIMARY KEY, $columnStaffName TEXT NOT NULL, $columnAction TEXT NOT NULL, $columnDetail TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE INDEX idx_${tableActivity}_$columnCreatedAt ON $tableActivity($columnCreatedAt)',
  ];
  static const List<String> supplierStatements = <String>[
    "ALTER TABLE $tableStockMovements ADD COLUMN $columnLocation TEXT NOT NULL DEFAULT 'shop'",
    'CREATE TABLE $tableSuppliers ($columnId TEXT PRIMARY KEY, $columnName TEXT NOT NULL, $columnPhone TEXT NOT NULL, $columnIsArchived INTEGER NOT NULL DEFAULT 0, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE TABLE $tableSupplierEntries ($columnId TEXT PRIMARY KEY, $columnSupplierId TEXT NOT NULL REFERENCES $tableSuppliers($columnId), $columnKind TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnNote TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
    'CREATE INDEX idx_${tableSupplierEntries}_$columnSupplierId ON $tableSupplierEntries($columnSupplierId)',
    'CREATE TABLE $tableRepairs ($columnId TEXT PRIMARY KEY, $columnNumber TEXT NOT NULL, $columnCustomerName TEXT NOT NULL, $columnPhone TEXT NOT NULL, $columnDescription TEXT NOT NULL, $columnNote TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnAdvanceCents INTEGER NOT NULL, $columnStatus TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL, $columnUpdatedAt INTEGER NOT NULL)',
  ];

  static final Map<int, List<String>> migrations = <int, List<String>>{
    1: catalogueStatements,
    2: salesStatements,
    3: ledgerStatements,
    4: noteStatements,
    5: staffStatements,
    6: supplierStatements,
    7: batchStatements,
    8: SyncSchema.statements,
    9: <String>[...indexStatements, ...SyncSchema.outboxStatements],
    10: <String>[
      "ALTER TABLE $tableCustomers ADD COLUMN $columnAddress TEXT NOT NULL DEFAULT ''",
      'CREATE TABLE $tableCashMovements ($columnId TEXT PRIMARY KEY, $columnKind TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnNote TEXT NOT NULL, $columnStaffName TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableCashMovements}_$columnCreatedAt ON $tableCashMovements($columnCreatedAt)',
      ...SyncSchema.triggersFor(tableCashMovements),
    ],
    11: <String>[
      'ALTER TABLE $tableItems ADD COLUMN $columnIsVatExempt INTEGER NOT NULL DEFAULT 0',
      "ALTER TABLE $tableItems ADD COLUMN $columnGroupId TEXT NOT NULL DEFAULT ''",
      'ALTER TABLE $tableSales ADD COLUMN $columnVatCents INTEGER NOT NULL DEFAULT 0',
      'CREATE TABLE $tableSerials ($columnId TEXT PRIMARY KEY, $columnItemId TEXT NOT NULL, $columnSerial TEXT NOT NULL, $columnSaleId TEXT NOT NULL, $columnWarrantyMonths INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableSerials}_$columnSerial ON $tableSerials($columnSerial)',
      'CREATE TABLE $tableQuotes ($columnId TEXT PRIMARY KEY, $columnNumber TEXT NOT NULL, $columnLabel TEXT NOT NULL, $columnPayload TEXT NOT NULL, $columnCustomerId TEXT, $columnTotalCents INTEGER NOT NULL, $columnStatus TEXT NOT NULL, $columnExpiresAt INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL, $columnUpdatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableQuotes}_$columnCreatedAt ON $tableQuotes($columnCreatedAt)',
      'CREATE TABLE $tablePurchases ($columnId TEXT PRIMARY KEY, $columnSupplierId TEXT NOT NULL, $columnInvoiceNo TEXT NOT NULL, $columnTotalCents INTEGER NOT NULL, $columnNote TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tablePurchases}_$columnSupplierId ON $tablePurchases($columnSupplierId, $columnCreatedAt)',
      'CREATE TABLE $tablePurchaseLines ($columnId TEXT PRIMARY KEY, $columnPurchaseId TEXT NOT NULL, $columnLineNo INTEGER NOT NULL, $columnItemId TEXT NOT NULL, $columnUnitName TEXT NOT NULL, $columnFactor INTEGER NOT NULL, $columnQtyMilli INTEGER NOT NULL, $columnUnitCostCents INTEGER NOT NULL)',
      'CREATE INDEX idx_${tablePurchaseLines}_$columnPurchaseId ON $tablePurchaseLines($columnPurchaseId)',
      'CREATE TABLE $tableIssuedCheques ($columnId TEXT PRIMARY KEY, $columnSupplierId TEXT NOT NULL, $columnCustomerName TEXT NOT NULL, $columnNumber TEXT NOT NULL, $columnBank TEXT NOT NULL, $columnChequeDate INTEGER NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnStatus TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL, $columnUpdatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableIssuedCheques}_$columnChequeDate ON $tableIssuedCheques($columnChequeDate)',
      'CREATE TABLE $tableConsignments ($columnId TEXT PRIMARY KEY, $columnItemId TEXT NOT NULL, $columnSupplierId TEXT NOT NULL, $columnQtyMilli INTEGER NOT NULL, $columnUnitCostCents INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableConsignments}_$columnItemId ON $tableConsignments($columnItemId, $columnCreatedAt)',
      for (final String table in <String>[tableSerials, tableQuotes, tablePurchases, tablePurchaseLines, tableIssuedCheques, tableConsignments]) ...SyncSchema.triggersFor(table),
    ],
    12: <String>['ALTER TABLE $tableItems ADD COLUMN $columnTracksSerials INTEGER NOT NULL DEFAULT 0'],
    13: <String>['CREATE INDEX IF NOT EXISTS idx_${tableSupplierEntries}_$columnCreatedAt ON $tableSupplierEntries($columnCreatedAt)'],
    14: <String>[
      'CREATE TABLE $tableIssuedChequeEvents ($columnId TEXT PRIMARY KEY, $columnChequeId TEXT NOT NULL, $columnStatus TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableIssuedChequeEvents}_${columnChequeId}_$columnCreatedAt ON $tableIssuedChequeEvents($columnChequeId, $columnCreatedAt)',
      ...SyncSchema.triggersFor(tableIssuedChequeEvents),
    ],
    15: <String>[
      "ALTER TABLE $tableCashUps ADD COLUMN $columnStaffName TEXT NOT NULL DEFAULT ''",
      'CREATE TABLE $tableDayCloses ($columnId TEXT PRIMARY KEY, $columnNumber TEXT NOT NULL, $columnDay INTEGER NOT NULL, $columnKind TEXT NOT NULL, $columnPayload TEXT NOT NULL, $columnStaffName TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableDayCloses}_${columnDay}_$columnCreatedAt ON $tableDayCloses($columnDay, $columnCreatedAt)',
      "ALTER TABLE $tablePurchases ADD COLUMN $columnKind TEXT NOT NULL DEFAULT 'invoice'",
      'ALTER TABLE $tablePurchases ADD COLUMN $columnDiscountCents INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE $tablePurchases ADD COLUMN $columnVatCents INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE $tablePurchases ADD COLUMN $columnFreightCents INTEGER NOT NULL DEFAULT 0',
      'CREATE TABLE $tablePurchaseOrders ($columnId TEXT PRIMARY KEY, $columnNumber TEXT NOT NULL, $columnSupplierId TEXT NOT NULL, $columnStatus TEXT NOT NULL, $columnPayload TEXT NOT NULL, $columnTotalCents INTEGER NOT NULL, $columnNote TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL, $columnUpdatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tablePurchaseOrders}_$columnSupplierId ON $tablePurchaseOrders($columnSupplierId, $columnCreatedAt)',
      'CREATE TABLE $tableStockTakes ($columnId TEXT PRIMARY KEY, $columnNumber TEXT NOT NULL, $columnLocation TEXT NOT NULL, $columnPayload TEXT NOT NULL, $columnAmountCents INTEGER NOT NULL, $columnStaffName TEXT NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableStockTakes}_$columnCreatedAt ON $tableStockTakes($columnCreatedAt)',
      'ALTER TABLE $tableRepairs ADD COLUMN $columnWarrantyMonths INTEGER NOT NULL DEFAULT 0',
      'CREATE TABLE $tableRepairParts ($columnId TEXT PRIMARY KEY, $columnRepairId TEXT NOT NULL, $columnItemId TEXT, $columnDescription TEXT NOT NULL, $columnQtyMilli INTEGER NOT NULL, $columnUnitPriceCents INTEGER NOT NULL, $columnCostCents INTEGER NOT NULL, $columnCreatedAt INTEGER NOT NULL)',
      'CREATE INDEX idx_${tableRepairParts}_$columnRepairId ON $tableRepairParts($columnRepairId)',
      for (final String table in <String>[tableDayCloses, tablePurchaseOrders, tableStockTakes, tableRepairParts]) ...SyncSchema.triggersFor(table),
    ],
    16: <String>[
      'CREATE INDEX IF NOT EXISTS idx_${tableSaleLines}_$columnItemId ON $tableSaleLines($columnItemId)',
      'CREATE INDEX IF NOT EXISTS idx_${tableStockMovements}_${columnItemId}_$columnCreatedAt ON $tableStockMovements($columnItemId, $columnCreatedAt)',
      'CREATE INDEX IF NOT EXISTS idx_${tableConsignments}_$columnSupplierId ON $tableConsignments($columnSupplierId, $columnItemId)',
    ],
  };
}
