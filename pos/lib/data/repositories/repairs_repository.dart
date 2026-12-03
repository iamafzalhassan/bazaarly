import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../models/item.dart';
import '../../models/payment_method.dart';
import '../../models/repair_job.dart';
import '../../models/repair_part.dart';
import '../../models/repair_status.dart';
import '../../models/shop_profile.dart';
import '../../models/stock_location.dart';
import '../../models/stock_reason.dart';
import '../../models/tender.dart';
import '../queries/repairs_queries.dart';
import '../sources/database_schema.dart';
import '../sources/preferences_source.dart';
import '../sources/sqflite_source.dart';
import 'batch_writes.dart';
import 'consignment_writes.dart';
import 'ledger_writes.dart';

class RepairsRepository {
  static const int _padWidth = 4;

  final PreferencesSource _preferences;

  final SqfliteSource _source;

  RepairsRepository(this._preferences, this._source);

  Future<List<RepairJob>> readAll() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableRepairs, orderBy: '${DatabaseSchema.columnCreatedAt} DESC');
    return rows
        .map(
          (Map<String, Object?> row) => RepairJob(
            advanceCents: row[DatabaseSchema.columnAdvanceCents] as int? ?? 0,
            estimateCents: row[DatabaseSchema.columnAmountCents] as int? ?? 0,
            warrantyMonths: row[DatabaseSchema.columnWarrantyMonths] as int? ?? 0,
            customerName: row[DatabaseSchema.columnCustomerName] as String? ?? '',
            device: row[DatabaseSchema.columnDescription] as String? ?? '',
            fault: row[DatabaseSchema.columnNote] as String? ?? '',
            id: row[DatabaseSchema.columnId] as String,
            number: row[DatabaseSchema.columnNumber] as String? ?? '',
            phone: row[DatabaseSchema.columnPhone] as String? ?? '',
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            updatedAt: row[DatabaseSchema.columnUpdatedAt] == null ? null : DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnUpdatedAt] as int),
            status: RepairStatus.fromName(row[DatabaseSchema.columnStatus] as String? ?? ''),
          ),
        )
        .toList();
  }

  Future<RepairJob> create({required int advanceCents, required int estimateCents, required String customerName, required String device, required String fault, required String phone}) async {
    final Database db = await _source.open();
    final String prefix = 'JOB-${_deviceLetter()}-';
    final int sequence = max(_preferences.getInt(PreferencesSource.keyRepairSequence), await _highestSequence(db, prefix)) + 1;
    final DateTime now = DateTime.now();
    final RepairJob job = RepairJob(
      advanceCents: advanceCents,
      estimateCents: estimateCents,
      customerName: customerName,
      device: device,
      fault: fault,
      id: LedgerWrites.newId(),
      number: '$prefix${sequence.toString().padLeft(_padWidth, '0')}',
      phone: phone,
      createdAt: now,
      status: RepairStatus.received,
    );
    await db.transaction((Transaction txn) async {
      await txn.insert(DatabaseSchema.tableRepairs, <String, Object?>{
        DatabaseSchema.columnAdvanceCents: job.advanceCents,
        DatabaseSchema.columnAmountCents: job.estimateCents,
        DatabaseSchema.columnCreatedAt: now.millisecondsSinceEpoch,
        DatabaseSchema.columnCustomerName: job.customerName,
        DatabaseSchema.columnDescription: job.device,
        DatabaseSchema.columnId: job.id,
        DatabaseSchema.columnNote: job.fault,
        DatabaseSchema.columnNumber: job.number,
        DatabaseSchema.columnPhone: job.phone,
        DatabaseSchema.columnStatus: job.status.name,
        DatabaseSchema.columnUpdatedAt: now.millisecondsSinceEpoch,
      });
      if (job.advanceCents > 0) await _advancePayment(txn, job, job.advanceCents, now.millisecondsSinceEpoch);
    });
    await _preferences.setInt(PreferencesSource.keyRepairSequence, sequence);
    return job;
  }

  Future<void> setStatus(RepairJob job, RepairStatus status, {int? finalCents, int? warrantyMonths}) async {
    final Database db = await _source.open();
    await db.update(
      DatabaseSchema.tableRepairs,
      <String, Object?>{DatabaseSchema.columnAmountCents: ?finalCents, DatabaseSchema.columnStatus: status.name, DatabaseSchema.columnUpdatedAt: DateTime.now().millisecondsSinceEpoch, DatabaseSchema.columnWarrantyMonths: ?warrantyMonths},
      where: '${DatabaseSchema.columnId} = ?',
      whereArgs: <Object>[job.id],
    );
  }

  Future<void> closeUnrepaired(RepairJob job, RepairStatus status, {required int keptCents}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int refundCents = job.advanceCents - keptCents;
    await db.transaction((Transaction txn) async {
      await txn.update(
        DatabaseSchema.tableRepairs,
        <String, Object?>{DatabaseSchema.columnAmountCents: keptCents, DatabaseSchema.columnStatus: status.name, DatabaseSchema.columnUpdatedAt: now},
        where: '${DatabaseSchema.columnId} = ?',
        whereArgs: <Object>[job.id],
      );
      if (refundCents > 0) {
        await LedgerWrites.payment(
          txn,
          amountCents: -refundCents,
          createdAt: now,
          tender: Tender(amountCents: refundCents, method: PaymentMethod.cash, reference: 'REFUND ${job.number}'),
        );
      }
      final List<Map<String, Object?>> parts = await txn.query(DatabaseSchema.tableRepairParts, where: '${DatabaseSchema.columnRepairId} = ?', whereArgs: <Object>[job.id]);
      for (final Map<String, Object?> part in parts) {
        await _putBack(
          txn,
          consumedAt: part[DatabaseSchema.columnCreatedAt] as int? ?? 0,
          createdAt: now,
          id: part[DatabaseSchema.columnId] as String,
          itemId: part[DatabaseSchema.columnItemId] as String?,
          jobNumber: job.number,
          qtyMilli: part[DatabaseSchema.columnQtyMilli] as int? ?? 0,
        );
      }
    });
  }

  Future<List<RepairPart>> readParts(String repairId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableRepairParts, orderBy: '${DatabaseSchema.columnCreatedAt}, rowid', where: '${DatabaseSchema.columnRepairId} = ?', whereArgs: <Object>[repairId]);
    return rows
        .map(
          (Map<String, Object?> row) => RepairPart(
            costCents: row[DatabaseSchema.columnCostCents] as int? ?? 0,
            qtyMilli: row[DatabaseSchema.columnQtyMilli] as int? ?? 0,
            unitPriceCents: row[DatabaseSchema.columnUnitPriceCents] as int? ?? 0,
            description: row[DatabaseSchema.columnDescription] as String? ?? '',
            id: row[DatabaseSchema.columnId] as String,
            itemId: row[DatabaseSchema.columnItemId] as String?,
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
          ),
        )
        .toList();
  }

  Future<void> addPart(RepairJob job, {required int qtyMilli, required int unitPriceCents, required Item item}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      await txn.insert(DatabaseSchema.tableRepairParts, <String, Object?>{
        DatabaseSchema.columnCostCents: item.baseUnit.costCents,
        DatabaseSchema.columnCreatedAt: now,
        DatabaseSchema.columnDescription: item.name,
        DatabaseSchema.columnId: LedgerWrites.newId(),
        DatabaseSchema.columnItemId: item.id,
        DatabaseSchema.columnQtyMilli: qtyMilli,
        DatabaseSchema.columnRepairId: job.id,
        DatabaseSchema.columnUnitPriceCents: unitPriceCents,
      });
      await BatchWrites.consume(txn, itemId: item.id, qtyMilli: qtyMilli);
      await ConsignmentWrites.consume(txn, createdAt: now, itemId: item.id, qtyMilli: qtyMilli, saleNumber: job.number);
      await txn.insert(DatabaseSchema.tableStockMovements, _partMovement(item.id, -qtyMilli, now));
    });
  }

  Future<void> removePart(RepairPart part, {required String jobNumber}) async {
    final Database db = await _source.open();
    await db.transaction(
      (Transaction txn) => _putBack(txn, consumedAt: part.createdAt.millisecondsSinceEpoch, createdAt: DateTime.now().millisecondsSinceEpoch, id: part.id, itemId: part.itemId, jobNumber: jobNumber, qtyMilli: part.qtyMilli),
    );
  }

  Future<void> _putBack(Transaction txn, {required int consumedAt, required int createdAt, required String id, String? itemId, required String jobNumber, required int qtyMilli}) async {
    await txn.delete(DatabaseSchema.tableRepairParts, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[id]);
    if (itemId == null || qtyMilli <= 0) return;
    await BatchWrites.restore(txn, itemId: itemId, qtyMilli: qtyMilli);
    await ConsignmentWrites.restore(txn, consumedAt: consumedAt, createdAt: createdAt, itemId: itemId, qtyMilli: qtyMilli, saleNumber: jobNumber, skipMilli: 0);
    await txn.insert(DatabaseSchema.tableStockMovements, _partMovement(itemId, qtyMilli, createdAt));
  }

  Future<int> _highestSequence(Database db, String prefix) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(RepairsQueries.highestSequence, <Object>[prefix.length + 1, '$prefix%']);
    return rows.first['top'] as int? ?? 0;
  }

  String _deviceLetter() {
    final String? raw = _preferences.getString(PreferencesSource.keyProfile);
    return raw == null ? 'A' : ShopProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>).deviceId;
  }

  Map<String, Object?> _partMovement(String itemId, int qtyMilli, int createdAt) => <String, Object?>{
    DatabaseSchema.columnCreatedAt: createdAt,
    DatabaseSchema.columnId: LedgerWrites.newId(),
    DatabaseSchema.columnItemId: itemId,
    DatabaseSchema.columnLocation: StockLocation.shop.name,
    DatabaseSchema.columnQtyMilli: qtyMilli,
    DatabaseSchema.columnReason: StockReason.repairPart.name,
  };

  Future<void> _advancePayment(Transaction txn, RepairJob job, int amountCents, int createdAt) => LedgerWrites.payment(
    txn,
    amountCents: amountCents,
    createdAt: createdAt,
    tender: Tender(amountCents: amountCents, method: PaymentMethod.cash, reference: 'ADVANCE ${job.number}'),
  );
}
