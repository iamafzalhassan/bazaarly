import 'package:sqflite/sqflite.dart';

import '../../core/extensions/number_formatting.dart';
import '../../models/issued_cheque_status.dart';
import '../../models/item.dart';
import '../../models/item_unit.dart';
import '../../models/ledger_entry.dart';
import '../../models/ledger_kind.dart';
import '../../models/stock_location.dart';
import '../../models/stock_reason.dart';
import '../../models/supplier.dart';
import '../../models/supplier_account.dart';
import '../../models/tender.dart';
import '../queries/suppliers_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'consignment_writes.dart';
import 'cost_writes.dart';
import 'ledger_writes.dart';

class SuppliersRepository {
  final SqfliteSource _source;

  SuppliersRepository(this._source);

  String newId() => LedgerWrites.newId();

  Future<List<SupplierAccount>> readAccounts() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(SuppliersQueries.accounts);
    return rows
        .map(
          (Map<String, Object?> row) => SupplierAccount(
            balanceCents: row['balance'] as int? ?? 0,
            supplier: Supplier(
              isArchived: row[DatabaseSchema.columnIsArchived] == 1,
              id: row[DatabaseSchema.columnId] as String,
              name: row[DatabaseSchema.columnName] as String? ?? '',
              phone: row[DatabaseSchema.columnPhone] as String? ?? '',
            ),
          ),
        )
        .toList();
  }

  Future<List<LedgerEntry>> readLedger(String supplierId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableSupplierEntries, orderBy: '${DatabaseSchema.columnCreatedAt} DESC', where: '${DatabaseSchema.columnSupplierId} = ?', whereArgs: <Object>[supplierId]);
    return rows
        .map(
          (Map<String, Object?> row) => LedgerEntry(
            amountCents: row[DatabaseSchema.columnAmountCents] as int? ?? 0,
            id: row[DatabaseSchema.columnId] as String,
            note: row[DatabaseSchema.columnNote] as String? ?? '',
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            kind: LedgerKind.fromName(row[DatabaseSchema.columnKind] as String? ?? ''),
          ),
        )
        .toList();
  }

  Future<void> save(Supplier supplier, {int openingBalanceCents = 0}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      final Map<String, Object?> values = <String, Object?>{DatabaseSchema.columnIsArchived: supplier.isArchived ? 1 : 0, DatabaseSchema.columnName: supplier.name, DatabaseSchema.columnPhone: supplier.phone};
      final int updated = await txn.update(DatabaseSchema.tableSuppliers, values, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[supplier.id]);
      if (updated == 0) await txn.insert(DatabaseSchema.tableSuppliers, <String, Object?>{...values, DatabaseSchema.columnCreatedAt: now, DatabaseSchema.columnId: supplier.id});
      if (openingBalanceCents != 0) await entry(txn, amountCents: openingBalanceCents, createdAt: now, kind: LedgerKind.opening, note: 'OPENING BALANCE', supplierId: supplier.id);
    });
  }

  Future<void> pay(Supplier supplier, {required int amountCents, required String note, Tender? cheque}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      await entry(txn, amountCents: -amountCents, createdAt: now, kind: LedgerKind.paidOut, note: note, supplierId: supplier.id);
      if (cheque == null) return;
      final String chequeId = LedgerWrites.newId();
      await txn.insert(DatabaseSchema.tableIssuedCheques, <String, Object?>{
        DatabaseSchema.columnAmountCents: amountCents,
        DatabaseSchema.columnBank: cheque.bank,
        DatabaseSchema.columnChequeDate: (cheque.chequeDate ?? DateTime.fromMillisecondsSinceEpoch(now)).millisecondsSinceEpoch,
        DatabaseSchema.columnCreatedAt: now,
        DatabaseSchema.columnCustomerName: supplier.name,
        DatabaseSchema.columnId: chequeId,
        DatabaseSchema.columnNumber: cheque.chequeNumber,
        DatabaseSchema.columnStatus: IssuedChequeStatus.issued.name,
        DatabaseSchema.columnSupplierId: supplier.id,
        DatabaseSchema.columnUpdatedAt: now,
      });
      await LedgerWrites.issuedChequeEvent(txn, chequeId: chequeId, createdAt: now, status: IssuedChequeStatus.issued);
    });
  }

  Future<void> receive({
    String batch = '',
    DateTime? expiry,
    bool isConsignment = false,
    required int extrasCents,
    required int qtyMilli,
    required int unitCostCents,
    required Item item,
    required ItemUnit unit,
    required StockLocation location,
    Supplier? supplier,
  }) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int goodsCents = (qtyMilli * unitCostCents + 500) ~/ 1000;
    final int landedUnitCents = qtyMilli == 0 ? unitCostCents : ((goodsCents + extrasCents) * 1000 + qtyMilli ~/ 2) ~/ qtyMilli;
    await db.transaction((Transaction txn) async {
      await txn.insert(DatabaseSchema.tableStockMovements, <String, Object?>{
        DatabaseSchema.columnCreatedAt: now,
        DatabaseSchema.columnId: LedgerWrites.newId(),
        DatabaseSchema.columnItemId: item.id,
        DatabaseSchema.columnLocation: location.name,
        DatabaseSchema.columnQtyMilli: qtyMilli * unit.factor,
        DatabaseSchema.columnReason: StockReason.purchase.name,
      });
      if (expiry != null) {
        await txn.insert(DatabaseSchema.tableBatches, <String, Object?>{
          DatabaseSchema.columnBatch: batch,
          DatabaseSchema.columnCreatedAt: now,
          DatabaseSchema.columnExpiryDate: expiry.millisecondsSinceEpoch,
          DatabaseSchema.columnId: LedgerWrites.newId(),
          DatabaseSchema.columnItemId: item.id,
          DatabaseSchema.columnQtyMilli: qtyMilli * unit.factor,
        });
      }
      if (unitCostCents > 0) await CostWrites.average(txn, createdAt: now, itemId: item.id, landedUnitCents: landedUnitCents, receivedBaseMilli: qtyMilli * unit.factor, unitName: unit.name);
      if (supplier != null && !isConsignment && goodsCents + extrasCents > 0) {
        await entry(txn, amountCents: goodsCents + extrasCents, createdAt: now, kind: LedgerKind.purchase, note: '${item.name}  ${qtyMilli.asQuantity} ${unit.name}', supplierId: supplier.id);
      }
      if (supplier != null && isConsignment && unitCostCents > 0) {
        await ConsignmentWrites.receive(txn, createdAt: now, factor: unit.factor, itemId: item.id, qtyMilli: qtyMilli, supplierId: supplier.id, unitCostCents: unitCostCents);
      }
    });
  }

  Future<void> addOwed(Supplier supplier, {required int amountCents, required String note}) async {
    final Database db = await _source.open();
    await db.transaction((Transaction txn) => entry(txn, amountCents: amountCents, createdAt: DateTime.now().millisecondsSinceEpoch, kind: LedgerKind.purchase, note: note, supplierId: supplier.id));
  }

  static Future<void> entry(Transaction txn, {required int amountCents, required int createdAt, required LedgerKind kind, required String note, required String supplierId}) =>
      txn.insert(DatabaseSchema.tableSupplierEntries, <String, Object?>{
        DatabaseSchema.columnAmountCents: amountCents,
        DatabaseSchema.columnCreatedAt: createdAt,
        DatabaseSchema.columnId: LedgerWrites.newId(),
        DatabaseSchema.columnKind: kind.name,
        DatabaseSchema.columnNote: note,
        DatabaseSchema.columnSupplierId: supplierId,
      });

  static List<ItemUnit> costedUnits(List<ItemUnit> units, ItemUnit unit, int landedUnitCents) => <ItemUnit>[
    for (final ItemUnit current in units)
      ItemUnit(
        costCents: current.name == unit.name ? landedUnitCents : (landedUnitCents * current.factor + unit.factor ~/ 2) ~/ unit.factor,
        factor: current.factor,
        minCents: current.minCents,
        retailCents: current.retailCents,
        wholesaleCents: current.wholesaleCents,
        name: current.name,
      ),
  ];
}
