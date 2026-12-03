import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/cart_line.dart';
import '../../models/customer.dart';
import '../../models/held_bill.dart';
import '../../models/price_tier.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'ledger_writes.dart';

class HeldBillsRepository {
  final SqfliteSource _source;

  HeldBillsRepository(this._source);

  String newId() => LedgerWrites.newId();

  Future<List<HeldBill>> readAll() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableHeldBills, orderBy: '${DatabaseSchema.columnCreatedAt} DESC');
    return rows.map(_toBill).toList();
  }

  Future<void> save(HeldBill bill) async {
    final Database db = await _source.open();
    final Map<String, dynamic> payload = <String, dynamic>{'customer': bill.customer?.toJson(), 'lines': bill.lines.map((CartLine line) => line.toJson()).toList(), 'tier': bill.tier.name};
    await db.insert(DatabaseSchema.tableHeldBills, <String, Object?>{
      DatabaseSchema.columnCreatedAt: bill.createdAt.millisecondsSinceEpoch,
      DatabaseSchema.columnId: bill.id,
      DatabaseSchema.columnLabel: bill.label,
      DatabaseSchema.columnPayload: jsonEncode(payload),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String id) async {
    final Database db = await _source.open();
    await db.delete(DatabaseSchema.tableHeldBills, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[id]);
  }

  HeldBill _toBill(Map<String, Object?> row) {
    final Map<String, dynamic> payload = jsonDecode(row[DatabaseSchema.columnPayload] as String? ?? '{}') as Map<String, dynamic>;
    return HeldBill(
      id: row[DatabaseSchema.columnId] as String,
      label: row[DatabaseSchema.columnLabel] as String? ?? '',
      lines: (payload['lines'] as List<dynamic>? ?? <dynamic>[]).map((dynamic e) => CartLine.fromJson(e as Map<String, dynamic>)).toList(),
      customer: payload['customer'] == null ? null : Customer.fromJson(payload['customer'] as Map<String, dynamic>),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
      tier: PriceTier.fromName(payload['tier'] as String? ?? ''),
    );
  }
}
