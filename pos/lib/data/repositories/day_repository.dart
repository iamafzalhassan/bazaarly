import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/cash_movement_kind.dart';
import '../../models/cash_up.dart';
import '../../models/day_close.dart';
import '../../models/day_close_kind.dart';
import '../../models/day_summary.dart';
import '../../models/expense.dart';
import '../../models/ledger_kind.dart';
import '../../models/payment_method.dart';
import '../../models/sale_kind.dart';
import '../../models/staff_member.dart';
import '../queries/day_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'ledger_writes.dart';

class DayRepository {
  static const String _latestFirst = '${DatabaseSchema.columnCreatedAt} DESC, rowid DESC';

  static final DateFormat _numberFormat = DateFormat('yyyyMMdd');

  final SqfliteSource _source;

  DayRepository(this._source);

  Future<DaySummary> readSummary(DateTime day) async {
    final Database db = await _source.open();
    final List<Object> range = _bounds(day);
    final List<Map<String, Object?>> sales = await db.rawQuery(DayQueries.sales, range);
    final List<Map<String, Object?>> methods = await db.rawQuery(DayQueries.methods, range);
    final List<Map<String, Object?>> expenses = await db.rawQuery(DayQueries.expenses, range);
    final List<Map<String, Object?>> cashUps = await db.query(DatabaseSchema.tableCashUps, limit: 1, orderBy: '${DatabaseSchema.columnCreatedAt} DESC', where: DayQueries.range, whereArgs: range);
    final List<Map<String, Object?>> movements = await db.rawQuery(DayQueries.movements, range);
    final List<Map<String, Object?>> supplierCash = await db.rawQuery(DayQueries.supplierCash, <Object>[...range, LedgerKind.paidOut.name]);
    int movement(CashMovementKind kind) => movements.where((Map<String, Object?> row) => row[DatabaseSchema.columnKind] == kind.name).fold(0, (int sum, Map<String, Object?> row) => sum + (row['total'] as int? ?? 0));
    int sumFor(SaleKind kind) => sales.where((Map<String, Object?> row) => row[DatabaseSchema.columnKind] == kind.name).fold(0, (int sum, Map<String, Object?> row) => sum + (row['total'] as int? ?? 0));
    return DaySummary(
      billCount: sales.where((Map<String, Object?> row) => row[DatabaseSchema.columnKind] == SaleKind.sale.name).fold(0, (int sum, Map<String, Object?> row) => sum + (row['bills'] as int? ?? 0)),
      cashCountedCents: cashUps.isEmpty ? 0 : cashUps.first[DatabaseSchema.columnCountedCents] as int? ?? 0,
      cashInCents: movement(CashMovementKind.cashIn),
      cashOutCents: movement(CashMovementKind.cashOut),
      cashUpExpectedCents: cashUps.isEmpty ? 0 : cashUps.first[DatabaseSchema.columnExpectedCents] as int? ?? 0,
      expensesCents: expenses.first['total'] as int? ?? 0,
      floatCents: movement(CashMovementKind.openingFloat),
      returnsCents: sumFor(SaleKind.saleReturn),
      salesCents: sumFor(SaleKind.sale),
      supplierCashCents: supplierCash.first['total'] as int? ?? 0,
      byMethod: <PaymentMethod, int>{for (final Map<String, Object?> row in methods) PaymentMethod.fromName(row[DatabaseSchema.columnMethod] as String? ?? ''): row['total'] as int? ?? 0},
      day: day,
      cashUpAt: cashUps.isEmpty ? null : DateTime.fromMillisecondsSinceEpoch(cashUps.first[DatabaseSchema.columnCreatedAt] as int? ?? 0),
    );
  }

  Future<List<Expense>> readExpenses(DateTime day) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableExpenses, orderBy: '${DatabaseSchema.columnCreatedAt} DESC', where: DayQueries.range, whereArgs: _bounds(day));
    return rows
        .map(
          (Map<String, Object?> row) => Expense(
            amountCents: row[DatabaseSchema.columnAmountCents] as int? ?? 0,
            category: row[DatabaseSchema.columnCategory] as String? ?? '',
            id: row[DatabaseSchema.columnId] as String,
            note: row[DatabaseSchema.columnNote] as String? ?? '',
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
          ),
        )
        .toList();
  }

  Future<void> addCashMovement({required int amountCents, required CashMovementKind kind, required String note, required String staffName}) async {
    final Database db = await _source.open();
    await db.insert(DatabaseSchema.tableCashMovements, <String, Object?>{
      DatabaseSchema.columnAmountCents: amountCents,
      DatabaseSchema.columnCreatedAt: DateTime.now().millisecondsSinceEpoch,
      DatabaseSchema.columnId: LedgerWrites.newId(),
      DatabaseSchema.columnKind: kind.name,
      DatabaseSchema.columnNote: note,
      DatabaseSchema.columnStaffName: staffName,
    });
  }

  Future<void> addExpense({required int amountCents, required String category, required String note}) async {
    final Database db = await _source.open();
    await db.insert(DatabaseSchema.tableExpenses, <String, Object?>{
      DatabaseSchema.columnAmountCents: amountCents,
      DatabaseSchema.columnCategory: category,
      DatabaseSchema.columnCreatedAt: DateTime.now().millisecondsSinceEpoch,
      DatabaseSchema.columnId: LedgerWrites.newId(),
      DatabaseSchema.columnNote: note,
    });
  }

  Future<void> recordCashUp({required int countedCents, required int expectedCents, required String note, required String staffName}) async {
    final Database db = await _source.open();
    await db.insert(DatabaseSchema.tableCashUps, <String, Object?>{
      DatabaseSchema.columnCountedCents: countedCents,
      DatabaseSchema.columnCreatedAt: DateTime.now().millisecondsSinceEpoch,
      DatabaseSchema.columnExpectedCents: expectedCents,
      DatabaseSchema.columnId: LedgerWrites.newId(),
      DatabaseSchema.columnNote: note,
      DatabaseSchema.columnStaffName: staffName,
    });
  }

  Future<List<CashUp>> readCashUps({required DateTime from, required DateTime to}) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(
      DatabaseSchema.tableCashUps,
      orderBy: '${DatabaseSchema.columnCreatedAt} DESC',
      where: DayQueries.range,
      whereArgs: <Object>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    return rows
        .map(
          (Map<String, Object?> row) => CashUp(
            countedCents: row[DatabaseSchema.columnCountedCents] as int? ?? 0,
            expectedCents: row[DatabaseSchema.columnExpectedCents] as int? ?? 0,
            id: row[DatabaseSchema.columnId] as String,
            note: row[DatabaseSchema.columnNote] as String? ?? '',
            staffName: (row[DatabaseSchema.columnStaffName] as String? ?? '').isEmpty ? StaffMember.owner.name : row[DatabaseSchema.columnStaffName] as String,
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
          ),
        )
        .toList();
  }

  Future<int> countSalesAfter(DateTime day, DateTime closedAt) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(DayQueries.salesAfterClose, <Object>[closedAt.millisecondsSinceEpoch, _bounds(day).last, SaleKind.sale.name]);
    return rows.first['bills'] as int? ?? 0;
  }

  Future<bool> hasAnyClose() async {
    final Database db = await _source.open();
    return (await db.query(DatabaseSchema.tableDayCloses, columns: <String>[DatabaseSchema.columnId], limit: 1)).isNotEmpty;
  }

  Future<bool> isClosed(DateTime day) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(
      DatabaseSchema.tableDayCloses,
      columns: <String>[DatabaseSchema.columnKind],
      limit: 1,
      orderBy: _latestFirst,
      where: '${DatabaseSchema.columnDay} = ?',
      whereArgs: <Object>[_startOf(day).millisecondsSinceEpoch],
    );
    return rows.isNotEmpty && DayCloseKind.fromName(rows.first[DatabaseSchema.columnKind] as String? ?? '') == DayCloseKind.close;
  }

  Future<DayClose?> readLatestClose(DateTime day) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableDayCloses, limit: 1, orderBy: _latestFirst, where: '${DatabaseSchema.columnDay} = ?', whereArgs: <Object>[_startOf(day).millisecondsSinceEpoch]);
    return rows.isEmpty ? null : _toClose(rows.first);
  }

  Future<List<DayClose>> readCloses({required DateTime from, required DateTime to}) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(
      DatabaseSchema.tableDayCloses,
      orderBy: '${DatabaseSchema.columnDay} DESC, $_latestFirst',
      where: '${DatabaseSchema.columnDay} >= ? AND ${DatabaseSchema.columnDay} < ?',
      whereArgs: <Object>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    final Set<int> seen = <int>{};
    return <DayClose>[
      for (final Map<String, Object?> row in rows)
        if (seen.add(row[DatabaseSchema.columnDay] as int? ?? 0) && DayCloseKind.fromName(row[DatabaseSchema.columnKind] as String? ?? '') == DayCloseKind.close) _toClose(row),
    ];
  }

  Future<DayClose> recordClose({required DayCloseKind kind, required String staffName, required DaySummary summary}) async {
    final Database db = await _source.open();
    final DateTime day = _startOf(summary.day);
    final List<Map<String, Object?>> latest = await db.rawQuery(DayQueries.latestClose, <Object>[day.millisecondsSinceEpoch]);
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int previous = latest.first['top'] as int? ?? 0;
    final DayClose close = DayClose(
      id: LedgerWrites.newId(),
      number: 'Z-${_numberFormat.format(day)}',
      staffName: staffName,
      createdAt: DateTime.fromMillisecondsSinceEpoch(previous >= now ? previous + 1 : now),
      day: day,
      kind: kind,
      summary: summary,
    );
    await db.insert(DatabaseSchema.tableDayCloses, <String, Object?>{
      DatabaseSchema.columnCreatedAt: close.createdAt.millisecondsSinceEpoch,
      DatabaseSchema.columnDay: day.millisecondsSinceEpoch,
      DatabaseSchema.columnId: close.id,
      DatabaseSchema.columnKind: kind.name,
      DatabaseSchema.columnNumber: close.number,
      DatabaseSchema.columnPayload: jsonEncode(summary.toJson()),
      DatabaseSchema.columnStaffName: staffName,
    });
    return close;
  }

  DayClose _toClose(Map<String, Object?> row) => DayClose(
    id: row[DatabaseSchema.columnId] as String,
    number: row[DatabaseSchema.columnNumber] as String? ?? '',
    staffName: row[DatabaseSchema.columnStaffName] as String? ?? '',
    createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
    day: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnDay] as int? ?? 0),
    kind: DayCloseKind.fromName(row[DatabaseSchema.columnKind] as String? ?? ''),
    summary: _summaryOf(row),
  );

  DaySummary _summaryOf(Map<String, Object?> row) {
    try {
      return DaySummary.fromJson(jsonDecode(row[DatabaseSchema.columnPayload] as String? ?? '{}') as Map<String, dynamic>);
    } catch (_) {
      return DaySummary(billCount: 0, cashCountedCents: 0, expensesCents: 0, returnsCents: 0, salesCents: 0, byMethod: const <PaymentMethod, int>{}, day: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnDay] as int? ?? 0));
    }
  }

  DateTime _startOf(DateTime day) => DateTime(day.year, day.month, day.day);

  List<Object> _bounds(DateTime day) {
    final DateTime start = DateTime(day.year, day.month, day.day);
    return <Object>[start.millisecondsSinceEpoch, DateTime(day.year, day.month, day.day + 1).millisecondsSinceEpoch];
  }
}
