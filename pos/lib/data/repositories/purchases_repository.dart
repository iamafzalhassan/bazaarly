import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/consigned_stock.dart';
import '../../models/consignment_statement.dart';
import '../../models/item_unit.dart';
import '../../models/ledger_kind.dart';
import '../../models/purchase.dart';
import '../../models/purchase_kind.dart';
import '../../models/purchase_line.dart';
import '../../models/purchase_order.dart';
import '../../models/purchase_order_status.dart';
import '../../models/stock_location.dart';
import '../../models/stock_reason.dart';
import '../../models/supplier.dart';
import '../queries/purchases_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'batch_writes.dart';
import 'consignment_writes.dart';
import 'cost_writes.dart';
import 'ledger_writes.dart';
import 'suppliers_repository.dart';

class PurchasesRepository {
  static const int _padWidth = 4;

  final SqfliteSource _source;

  PurchasesRepository(this._source);

  Future<void> cancelOrder(String orderId) async {
    final Database db = await _source.open();
    await db.transaction((Transaction txn) => _setOrderStatus(txn, orderId, PurchaseOrderStatus.cancelled, DateTime.now().millisecondsSinceEpoch));
  }

  Future<PurchaseOrder> createOrder(Supplier supplier, {required String deviceLetter, required String note, required List<PurchaseLine> lines}) async {
    final Database db = await _source.open();
    final String prefix = 'PO-$deviceLetter-';
    final List<Map<String, Object?>> top = await db.rawQuery(PurchasesQueries.highestOrderSequence, <Object>[prefix.length + 1, '$prefix%']);
    final DateTime now = DateTime.now();
    final PurchaseOrder order = PurchaseOrder(
      totalCents: lines.fold(0, (int sum, PurchaseLine line) => sum + line.totalCents),
      id: LedgerWrites.newId(),
      note: note,
      number: '$prefix${((top.first['top'] as int? ?? 0) + 1).toString().padLeft(_padWidth, '0')}',
      supplierId: supplier.id,
      lines: lines,
      createdAt: now,
      updatedAt: now,
      status: PurchaseOrderStatus.open,
    );
    await db.insert(DatabaseSchema.tablePurchaseOrders, <String, Object?>{
      DatabaseSchema.columnCreatedAt: now.millisecondsSinceEpoch,
      DatabaseSchema.columnId: order.id,
      DatabaseSchema.columnNote: note,
      DatabaseSchema.columnNumber: order.number,
      DatabaseSchema.columnPayload: jsonEncode(lines.map((PurchaseLine line) => line.toJson()).toList()),
      DatabaseSchema.columnStatus: order.status.name,
      DatabaseSchema.columnSupplierId: supplier.id,
      DatabaseSchema.columnTotalCents: order.totalCents,
      DatabaseSchema.columnUpdatedAt: now.millisecondsSinceEpoch,
    });
    return order;
  }

  Future<List<ConsignedStock>> readConsigned(String supplierId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(PurchasesQueries.consigned, <Object>[supplierId]);
    return rows.map((Map<String, Object?> row) => ConsignedStock(remainingMilli: row['remaining'] as int? ?? 0, itemId: row['item_id'] as String? ?? '', itemName: row['item_name'] as String? ?? 'REMOVED ITEM')).toList();
  }

  Future<ConsignmentStatement> readConsignmentStatement(String supplierId, {required DateTime from, required DateTime to}) async {
    final Database db = await _source.open();
    final List<Object> range = <Object>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch];
    final List<Object> soldArgs = <Object>[...range, StockReason.supplierReturn.name, StockReason.purchase.name];
    final List<Map<String, Object?>> rows = await db.rawQuery(PurchasesQueries.consignmentStatement, <Object>[
      ...range,
      StockReason.purchase.name,
      ...soldArgs,
      ...soldArgs,
      ...range,
      StockReason.supplierReturn.name,
      to.millisecondsSinceEpoch,
      supplierId,
    ]);
    final List<Map<String, Object?>> paid = await db.rawQuery(PurchasesQueries.paidInRange, <Object>[supplierId, LedgerKind.paidOut.name, ...range]);
    final List<Map<String, Object?>> balance = await db.rawQuery(PurchasesQueries.supplierBalance, <Object>[supplierId]);
    return ConsignmentStatement(
      balanceCents: balance.first['total'] as int? ?? 0,
      paidCents: paid.first['total'] as int? ?? 0,
      lines: <ConsignmentStatementLine>[
        for (final Map<String, Object?> row in rows)
          if ((row['received'] as int? ?? 0) != 0 || (row['sold'] as int? ?? 0) != 0 || (row['returned'] as int? ?? 0) != 0 || (row['remaining'] as int? ?? 0) > 0)
            ConsignmentStatementLine(
              receivedMilli: row['received'] as int? ?? 0,
              remainingMilli: row['remaining'] as int? ?? 0,
              returnedMilli: row['returned'] as int? ?? 0,
              soldCents: ((row['sold_value'] as int? ?? 0) + 500) ~/ 1000,
              soldMilli: row['sold'] as int? ?? 0,
              itemName: row['item_name'] as String? ?? 'REMOVED ITEM',
              unitName: _baseUnitName(row['units'] as String?),
            ),
      ],
    );
  }

  Future<Map<String, int>> readLastCosts(String supplierId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(PurchasesQueries.lastCosts, <Object>[supplierId, PurchaseKind.invoice.name]);
    final Map<String, int> costs = <String, int>{};
    for (final Map<String, Object?> row in rows) {
      costs.putIfAbsent(PurchaseLine.costKey(row[DatabaseSchema.columnItemId] as String? ?? '', row[DatabaseSchema.columnUnitName] as String? ?? ''), () => row[DatabaseSchema.columnUnitCostCents] as int? ?? 0);
    }
    return costs;
  }

  Future<List<PurchaseLine>> readLines(String purchaseId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(PurchasesQueries.lines, <Object>[purchaseId]);
    return rows
        .map(
          (Map<String, Object?> row) => PurchaseLine(
            factor: row[DatabaseSchema.columnFactor] as int? ?? 1,
            qtyMilli: row[DatabaseSchema.columnQtyMilli] as int? ?? 0,
            unitCostCents: row[DatabaseSchema.columnUnitCostCents] as int? ?? 0,
            batch: row['batch'] as String? ?? '',
            itemId: row[DatabaseSchema.columnItemId] as String? ?? '',
            itemName: row['item_name'] as String? ?? 'REMOVED ITEM',
            unitName: row[DatabaseSchema.columnUnitName] as String? ?? '',
            expiry: row['expiry'] == null ? null : DateTime.fromMillisecondsSinceEpoch(row['expiry'] as int),
          ),
        )
        .toList();
  }

  Future<List<PurchaseOrder>> readOrders(String supplierId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tablePurchaseOrders, orderBy: '${DatabaseSchema.columnCreatedAt} DESC', where: '${DatabaseSchema.columnSupplierId} = ?', whereArgs: <Object>[supplierId]);
    return rows
        .map(
          (Map<String, Object?> row) => PurchaseOrder(
            totalCents: row[DatabaseSchema.columnTotalCents] as int? ?? 0,
            id: row[DatabaseSchema.columnId] as String,
            note: row[DatabaseSchema.columnNote] as String? ?? '',
            number: row[DatabaseSchema.columnNumber] as String? ?? '',
            supplierId: row[DatabaseSchema.columnSupplierId] as String? ?? '',
            lines: (jsonDecode(row[DatabaseSchema.columnPayload] as String? ?? '[]') as List<dynamic>).map((dynamic json) => PurchaseLine.fromJson(json as Map<String, dynamic>)).toList(),
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            updatedAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnUpdatedAt] as int? ?? 0),
            status: PurchaseOrderStatus.fromName(row[DatabaseSchema.columnStatus] as String? ?? ''),
          ),
        )
        .toList();
  }

  Future<List<Purchase>> readPurchases(String supplierId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(PurchasesQueries.purchases, <Object>[supplierId]);
    return rows
        .map(
          (Map<String, Object?> row) => Purchase(
            discountCents: row[DatabaseSchema.columnDiscountCents] as int? ?? 0,
            freightCents: row[DatabaseSchema.columnFreightCents] as int? ?? 0,
            lineCount: row['line_count'] as int? ?? 0,
            totalCents: row[DatabaseSchema.columnTotalCents] as int? ?? 0,
            vatCents: row[DatabaseSchema.columnVatCents] as int? ?? 0,
            id: row[DatabaseSchema.columnId] as String,
            invoiceNo: row[DatabaseSchema.columnInvoiceNo] as String? ?? '',
            note: row[DatabaseSchema.columnNote] as String? ?? '',
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            kind: PurchaseKind.fromName(row[DatabaseSchema.columnKind] as String? ?? ''),
          ),
        )
        .toList();
  }

  Future<void> returnConsignment(Supplier supplier, {required Map<String, int> qtyMilliByItem, required StockLocation location}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      for (final MapEntry<String, int> entry in qtyMilliByItem.entries) {
        final int returned = await ConsignmentWrites.giveBack(txn, createdAt: now, qtyMilli: entry.value, itemId: entry.key, supplierId: supplier.id);
        if (returned <= 0) continue;
        await BatchWrites.consume(txn, itemId: entry.key, qtyMilli: returned);
        await txn.insert(DatabaseSchema.tableStockMovements, _movement(entry.key, -returned, StockReason.supplierReturn, now, location));
      }
    });
  }

  Future<void> save(
    Supplier supplier, {
    required bool isConsignment,
    bool isVatInCost = false,
    int discountCents = 0,
    int freightCents = 0,
    int vatCents = 0,
    required String invoiceNo,
    required List<PurchaseLine> lines,
    required StockLocation location,
    String? orderId,
  }) async {
    if (lines.isEmpty) return;
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int linesCents = lines.fold(0, (int sum, PurchaseLine line) => sum + line.totalCents);
    final int discount = isConsignment ? 0 : discountCents;
    final int freight = isConsignment ? 0 : freightCents;
    final int vat = isConsignment ? 0 : vatCents;
    final int totalCents = linesCents - discount + freight + vat;
    final List<int> extraByLine = _allocate(freight - discount + (isVatInCost ? vat : 0), lines);
    final String purchaseId = LedgerWrites.newId();
    await db.transaction((Transaction txn) async {
      await txn.insert(DatabaseSchema.tablePurchases, <String, Object?>{
        DatabaseSchema.columnCreatedAt: now,
        DatabaseSchema.columnDiscountCents: discount,
        DatabaseSchema.columnFreightCents: freight,
        DatabaseSchema.columnId: purchaseId,
        DatabaseSchema.columnInvoiceNo: invoiceNo,
        DatabaseSchema.columnKind: PurchaseKind.invoice.name,
        DatabaseSchema.columnNote: isConsignment ? Purchase.consignmentNote : '',
        DatabaseSchema.columnSupplierId: supplier.id,
        DatabaseSchema.columnTotalCents: totalCents,
        DatabaseSchema.columnVatCents: vat,
      });
      for (int index = 0; index < lines.length; index++) {
        final PurchaseLine line = lines[index];
        final String lineId = await _insertLine(txn, purchaseId: purchaseId, lineNo: index + 1, line: line);
        await txn.insert(DatabaseSchema.tableStockMovements, _movement(line.itemId, line.baseMilli, StockReason.purchase, now, location));
        final DateTime? expiry = line.expiry;
        if (expiry != null) {
          await txn.insert(DatabaseSchema.tableBatches, <String, Object?>{
            DatabaseSchema.columnBatch: line.batch,
            DatabaseSchema.columnCreatedAt: now,
            DatabaseSchema.columnExpiryDate: expiry.millisecondsSinceEpoch,
            DatabaseSchema.columnId: lineId,
            DatabaseSchema.columnItemId: line.itemId,
            DatabaseSchema.columnQtyMilli: line.baseMilli,
          });
        }
        if (line.unitCostCents > 0 && line.qtyMilli > 0) {
          final int landedUnitCents = ((line.totalCents + extraByLine[index]) * 1000 + line.qtyMilli ~/ 2) ~/ line.qtyMilli;
          await CostWrites.average(txn, createdAt: now, itemId: line.itemId, landedUnitCents: landedUnitCents, receivedBaseMilli: line.baseMilli, unitName: line.unitName);
        }
        if (isConsignment && line.unitCostCents > 0) {
          await ConsignmentWrites.receive(txn, createdAt: now, factor: line.factor, itemId: line.itemId, qtyMilli: line.qtyMilli, supplierId: supplier.id, unitCostCents: line.unitCostCents);
        }
      }
      if (!isConsignment && totalCents > 0) {
        await SuppliersRepository.entry(txn, amountCents: totalCents, createdAt: now, kind: LedgerKind.purchase, note: 'INVOICE $invoiceNo'.trim(), supplierId: supplier.id);
      }
      if (orderId != null) await _setOrderStatus(txn, orderId, PurchaseOrderStatus.received, now);
    });
  }

  Future<void> sendBack(Supplier supplier, {required String referenceNo, required List<PurchaseLine> lines, required StockLocation location}) async {
    if (lines.isEmpty) return;
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    final String purchaseId = LedgerWrites.newId();
    await db.transaction((Transaction txn) async {
      int totalCents = 0;
      for (int index = 0; index < lines.length; index++) {
        final PurchaseLine line = lines[index];
        await _insertLine(txn, purchaseId: purchaseId, lineNo: index + 1, line: line);
        await BatchWrites.consume(txn, itemId: line.itemId, qtyMilli: line.baseMilli);
        await txn.insert(DatabaseSchema.tableStockMovements, _movement(line.itemId, -line.baseMilli, StockReason.supplierReturn, now, location));
        final int consignedMilli = await ConsignmentWrites.giveBack(txn, createdAt: now, qtyMilli: line.baseMilli, itemId: line.itemId, supplierId: supplier.id);
        totalCents += line.baseMilli <= 0 ? 0 : line.totalCents * (line.baseMilli - consignedMilli) ~/ line.baseMilli;
      }
      await txn.insert(DatabaseSchema.tablePurchases, <String, Object?>{
        DatabaseSchema.columnCreatedAt: now,
        DatabaseSchema.columnId: purchaseId,
        DatabaseSchema.columnInvoiceNo: referenceNo,
        DatabaseSchema.columnKind: PurchaseKind.debitNote.name,
        DatabaseSchema.columnNote: '',
        DatabaseSchema.columnSupplierId: supplier.id,
        DatabaseSchema.columnTotalCents: totalCents,
      });
      if (totalCents > 0) {
        await SuppliersRepository.entry(txn, amountCents: -totalCents, createdAt: now, kind: LedgerKind.debitNote, note: 'DEBIT NOTE $referenceNo'.trim(), supplierId: supplier.id);
      }
    });
  }

  Future<String> _insertLine(Transaction txn, {required String purchaseId, required int lineNo, required PurchaseLine line}) async {
    final String lineId = LedgerWrites.newId();
    await txn.insert(DatabaseSchema.tablePurchaseLines, <String, Object?>{
      DatabaseSchema.columnFactor: line.factor,
      DatabaseSchema.columnId: lineId,
      DatabaseSchema.columnItemId: line.itemId,
      DatabaseSchema.columnLineNo: lineNo,
      DatabaseSchema.columnPurchaseId: purchaseId,
      DatabaseSchema.columnQtyMilli: line.qtyMilli,
      DatabaseSchema.columnUnitCostCents: line.unitCostCents,
      DatabaseSchema.columnUnitName: line.unitName,
    });
    return lineId;
  }

  Future<void> _setOrderStatus(Transaction txn, String orderId, PurchaseOrderStatus status, int now) =>
      txn.update(DatabaseSchema.tablePurchaseOrders, <String, Object?>{DatabaseSchema.columnStatus: status.name, DatabaseSchema.columnUpdatedAt: now}, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[orderId]);

  String _baseUnitName(String? units) {
    if (units == null) return '';
    final List<dynamic> parsed = jsonDecode(units) as List<dynamic>;
    return parsed.isEmpty ? '' : ItemUnit.fromJson(parsed.first as Map<String, dynamic>).name;
  }

  Map<String, Object?> _movement(String itemId, int qtyMilli, StockReason reason, int createdAt, StockLocation location) => <String, Object?>{
    DatabaseSchema.columnCreatedAt: createdAt,
    DatabaseSchema.columnId: LedgerWrites.newId(),
    DatabaseSchema.columnItemId: itemId,
    DatabaseSchema.columnLocation: location.name,
    DatabaseSchema.columnQtyMilli: qtyMilli,
    DatabaseSchema.columnReason: reason.name,
  };

  static List<int> _allocate(int extraCents, List<PurchaseLine> lines) {
    final int linesCents = lines.fold(0, (int sum, PurchaseLine line) => sum + line.totalCents);
    if (extraCents == 0 || linesCents <= 0) return List<int>.filled(lines.length, 0);
    final List<int> shares = <int>[for (final PurchaseLine line in lines) extraCents * line.totalCents ~/ linesCents];
    shares[shares.length - 1] += extraCents - shares.fold(0, (int sum, int share) => sum + share);
    return shares;
  }
}
