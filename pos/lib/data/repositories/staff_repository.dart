import 'package:sqflite/sqflite.dart';

import '../../core/utils/background.dart';
import '../../core/utils/pin_hasher.dart';
import '../../models/activity_entry.dart';
import '../../models/staff_member.dart';
import '../../models/staff_role.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'ledger_writes.dart';

class StaffRepository {
  static const int activityLimit = 200;

  final SqfliteSource _source;

  StaffRepository(this._source);

  String newId() => LedgerWrites.newId();

  Future<List<StaffMember>> readAll() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableStaff, orderBy: '${DatabaseSchema.columnName} COLLATE NOCASE');
    return rows.map(_toMember).toList();
  }

  Future<void> save(StaffMember member, {String? pin}) async {
    final Database db = await _source.open();
    final Map<String, Object?> values = <String, Object?>{DatabaseSchema.columnIsActive: member.isActive ? 1 : 0, DatabaseSchema.columnName: member.name, DatabaseSchema.columnRole: member.role.name};
    if (pin != null) values[DatabaseSchema.columnPinHash] = PinHasher.hash(pin);
    final int updated = await db.update(DatabaseSchema.tableStaff, values, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[member.id]);
    if (updated == 0) await db.insert(DatabaseSchema.tableStaff, <String, Object?>{...values, DatabaseSchema.columnCreatedAt: DateTime.now().millisecondsSinceEpoch, DatabaseSchema.columnId: member.id});
  }

  Future<StaffMember?> signIn(String pin) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableStaff, where: '${DatabaseSchema.columnIsActive} = 1');
    final int index = await _firstMatch(pin, rows);
    return index < 0 ? null : _toMember(rows[index]);
  }

  Future<bool> isPinTaken(String pin, {String? exceptId}) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableStaff);
    return await _firstMatch(pin, rows.where((Map<String, Object?> row) => row[DatabaseSchema.columnId] != exceptId).toList()) >= 0;
  }

  Future<void> log({required String action, required String detail, required String staffName}) async {
    final Database db = await _source.open();
    await db.insert(DatabaseSchema.tableActivity, <String, Object?>{
      DatabaseSchema.columnAction: action,
      DatabaseSchema.columnCreatedAt: DateTime.now().millisecondsSinceEpoch,
      DatabaseSchema.columnDetail: detail,
      DatabaseSchema.columnId: LedgerWrites.newId(),
      DatabaseSchema.columnStaffName: staffName,
    });
  }

  Future<List<ActivityEntry>> readActivity({required DateTime from, required DateTime to}) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(
      DatabaseSchema.tableActivity,
      limit: activityLimit,
      orderBy: '${DatabaseSchema.columnCreatedAt} DESC',
      where: '${DatabaseSchema.columnCreatedAt} >= ? AND ${DatabaseSchema.columnCreatedAt} < ?',
      whereArgs: <Object>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    return rows
        .map(
          (Map<String, Object?> row) => ActivityEntry(
            action: row[DatabaseSchema.columnAction] as String? ?? '',
            detail: row[DatabaseSchema.columnDetail] as String? ?? '',
            staffName: row[DatabaseSchema.columnStaffName] as String? ?? '',
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
          ),
        )
        .toList();
  }

  StaffMember _toMember(Map<String, Object?> row) => StaffMember(
    isActive: row[DatabaseSchema.columnIsActive] == 1,
    id: row[DatabaseSchema.columnId] as String,
    name: row[DatabaseSchema.columnName] as String? ?? '',
    role: StaffRole.fromName(row[DatabaseSchema.columnRole] as String? ?? ''),
  );

  static Future<int> _firstMatch(String pin, List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) return -1;
    return _firstMatchingHash(pin, <String>[for (final Map<String, Object?> row in rows) row[DatabaseSchema.columnPinHash] as String? ?? '']);
  }

  static Future<int> _firstMatchingHash(String pin, List<String> hashes) => runInBackground(() => hashes.indexWhere((String hash) => PinHasher.matches(pin, hash)));
}
