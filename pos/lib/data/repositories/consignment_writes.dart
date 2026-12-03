import 'package:sqflite/sqflite.dart';

import '../../models/ledger_kind.dart';
import '../sources/database_schema.dart';
import 'ledger_writes.dart';
import 'suppliers_repository.dart';

class ConsignmentWrites {
  static Future<void> receive(Transaction txn, {required int createdAt, required int factor, required int qtyMilli, required int unitCostCents, required String itemId, required String supplierId}) async {
    final int baseMilli = qtyMilli * (factor < 1 ? 1 : factor);
    if (baseMilli <= 0) return;
    final int costMilliCents = qtyMilli * unitCostCents;
    final int baseCostCents = costMilliCents ~/ baseMilli;
    final int roundedUpMilli = costMilliCents - baseMilli * baseCostCents;
    if (roundedUpMilli < baseMilli) await _insert(txn, createdAt: createdAt, qtyMilli: baseMilli - roundedUpMilli, unitCostCents: baseCostCents, itemId: itemId, supplierId: supplierId);
    if (roundedUpMilli > 0) await _insert(txn, createdAt: createdAt, qtyMilli: roundedUpMilli, unitCostCents: baseCostCents + 1, itemId: itemId, supplierId: supplierId);
  }

  static Future<void> consume(Transaction txn, {required int createdAt, required int qtyMilli, required String itemId, required String saleNumber}) async {
    if (qtyMilli <= 0) return;
    int needed = qtyMilli;
    final Map<String, int> owedBySupplier = <String, int>{};
    for (final ({int qtyMilli, int unitCostCents, String supplierId}) open in await _openRows(txn, itemId: itemId)) {
      if (needed == 0) break;
      final int taken = open.qtyMilli < needed ? open.qtyMilli : needed;
      needed -= taken;
      await _insert(txn, createdAt: createdAt, qtyMilli: -taken, unitCostCents: open.unitCostCents, itemId: itemId, supplierId: open.supplierId);
      owedBySupplier[open.supplierId] = (owedBySupplier[open.supplierId] ?? 0) + (taken * open.unitCostCents + 500) ~/ 1000;
    }
    for (final MapEntry<String, int> owed in owedBySupplier.entries) {
      if (owed.value <= 0 || owed.key.isEmpty) continue;
      await SuppliersRepository.entry(txn, amountCents: owed.value, createdAt: createdAt, kind: LedgerKind.purchase, note: 'CONSIGNMENT SOLD $saleNumber', supplierId: owed.key);
    }
  }

  static Future<void> restore(Transaction txn, {required int consumedAt, required int createdAt, required int qtyMilli, required int skipMilli, required String itemId, required String saleNumber}) async {
    if (qtyMilli <= 0) return;
    final List<Map<String, Object?>> rows = await txn.query(
      DatabaseSchema.tableConsignments,
      columns: <String>[DatabaseSchema.columnQtyMilli, DatabaseSchema.columnSupplierId, DatabaseSchema.columnUnitCostCents],
      orderBy: 'rowid DESC',
      where: '${DatabaseSchema.columnItemId} = ? AND ${DatabaseSchema.columnCreatedAt} = ? AND ${DatabaseSchema.columnQtyMilli} < 0',
      whereArgs: <Object>[itemId, consumedAt],
    );
    int needed = qtyMilli;
    int skipped = skipMilli;
    final Map<String, int> reversedBySupplier = <String, int>{};
    for (final Map<String, Object?> row in rows) {
      if (needed == 0) break;
      final int consumed = -(row[DatabaseSchema.columnQtyMilli] as int? ?? 0);
      final int passed = consumed < skipped ? consumed : skipped;
      skipped -= passed;
      final int open = consumed - passed;
      if (open <= 0) continue;
      final int restored = open < needed ? open : needed;
      needed -= restored;
      final int unitCostCents = row[DatabaseSchema.columnUnitCostCents] as int? ?? 0;
      final String supplierId = row[DatabaseSchema.columnSupplierId] as String? ?? '';
      await _insert(txn, createdAt: createdAt, qtyMilli: restored, unitCostCents: unitCostCents, itemId: itemId, supplierId: supplierId);
      reversedBySupplier[supplierId] = (reversedBySupplier[supplierId] ?? 0) + (restored * unitCostCents + 500) ~/ 1000;
    }
    for (final MapEntry<String, int> reversed in reversedBySupplier.entries) {
      if (reversed.value <= 0 || reversed.key.isEmpty) continue;
      await SuppliersRepository.entry(txn, amountCents: -reversed.value, createdAt: createdAt, kind: LedgerKind.adjustment, note: 'CONSIGNMENT RETURNED $saleNumber', supplierId: reversed.key);
    }
  }

  static Future<int> giveBack(Transaction txn, {required int createdAt, required int qtyMilli, required String itemId, required String supplierId}) async {
    if (qtyMilli <= 0) return 0;
    int needed = qtyMilli;
    for (final ({int qtyMilli, int unitCostCents, String supplierId}) open in await _openRows(txn, itemId: itemId, supplierId: supplierId)) {
      if (needed == 0) break;
      final int taken = open.qtyMilli < needed ? open.qtyMilli : needed;
      needed -= taken;
      await _insert(txn, createdAt: createdAt, qtyMilli: -taken, unitCostCents: open.unitCostCents, itemId: itemId, supplierId: supplierId);
    }
    return qtyMilli - needed;
  }

  static Future<List<({int qtyMilli, int unitCostCents, String supplierId})>> _openRows(Transaction txn, {required String itemId, String? supplierId}) async {
    final List<Map<String, Object?>> rows = await txn.query(
      DatabaseSchema.tableConsignments,
      columns: <String>[DatabaseSchema.columnQtyMilli, DatabaseSchema.columnSupplierId, DatabaseSchema.columnUnitCostCents],
      orderBy: '${DatabaseSchema.columnCreatedAt}, ${DatabaseSchema.columnId}',
      where: supplierId == null ? '${DatabaseSchema.columnItemId} = ?' : '${DatabaseSchema.columnItemId} = ? AND ${DatabaseSchema.columnSupplierId} = ?',
      whereArgs: <Object>[itemId, ?supplierId],
    );
    final Map<String, int> consumedBySupplier = <String, int>{};
    for (final Map<String, Object?> row in rows) {
      final int qty = row[DatabaseSchema.columnQtyMilli] as int? ?? 0;
      final String supplier = row[DatabaseSchema.columnSupplierId] as String? ?? '';
      if (qty < 0) consumedBySupplier[supplier] = (consumedBySupplier[supplier] ?? 0) - qty;
    }
    final List<({int qtyMilli, int unitCostCents, String supplierId})> open = <({int qtyMilli, int unitCostCents, String supplierId})>[];
    for (final Map<String, Object?> row in rows) {
      int available = row[DatabaseSchema.columnQtyMilli] as int? ?? 0;
      if (available <= 0) continue;
      final String supplier = row[DatabaseSchema.columnSupplierId] as String? ?? '';
      final int consumed = consumedBySupplier[supplier] ?? 0;
      final int settled = available < consumed ? available : consumed;
      consumedBySupplier[supplier] = consumed - settled;
      available -= settled;
      if (available > 0) open.add((qtyMilli: available, unitCostCents: row[DatabaseSchema.columnUnitCostCents] as int? ?? 0, supplierId: supplier));
    }
    return open;
  }

  static Future<void> _insert(Transaction txn, {required int createdAt, required int qtyMilli, required int unitCostCents, required String itemId, required String supplierId}) =>
      txn.insert(DatabaseSchema.tableConsignments, <String, Object?>{
        DatabaseSchema.columnCreatedAt: createdAt,
        DatabaseSchema.columnId: LedgerWrites.newId(),
        DatabaseSchema.columnItemId: itemId,
        DatabaseSchema.columnQtyMilli: qtyMilli,
        DatabaseSchema.columnSupplierId: supplierId,
        DatabaseSchema.columnUnitCostCents: unitCostCents,
      });
}
