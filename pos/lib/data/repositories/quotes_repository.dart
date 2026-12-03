import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/cart_line.dart';
import '../../models/customer.dart';
import '../../models/price_tier.dart';
import '../../models/quote.dart';
import '../../models/quote_status.dart';
import '../../models/shop_profile.dart';
import '../sources/database_schema.dart';
import '../sources/preferences_source.dart';
import '../sources/sqflite_source.dart';
import 'ledger_writes.dart';

class QuotesRepository {
  static const int _padWidth = 4;

  static const String _prefix = 'Q';

  final PreferencesSource _preferences;

  final SqfliteSource _source;

  QuotesRepository(this._preferences, this._source);

  Future<List<Quote>> readAll() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableQuotes, orderBy: '${DatabaseSchema.columnCreatedAt} DESC');
    return rows.map(_toQuote).toList();
  }

  Future<Quote> create({required String label, required List<CartLine> lines, Customer? customer, required int validDays, required PriceTier tier}) async {
    final Database db = await _source.open();
    final DateTime now = DateTime.now();
    final String prefix = '$_prefix-${_deviceLetter()}-';
    final Map<String, dynamic> payload = <String, dynamic>{'customer': customer?.toJson(), 'lines': lines.map((CartLine line) => line.toJson()).toList(), 'tier': tier.name};
    return db.transaction((Transaction txn) async {
      final Quote quote = Quote(
        totalCents: lines.fold(0, (int sum, CartLine line) => sum + line.amountCents),
        id: LedgerWrites.newId(),
        label: label,
        number: '$prefix${(await _lastSequence(txn, prefix) + 1).toString().padLeft(_padWidth, '0')}',
        lines: lines,
        customer: customer,
        createdAt: now,
        expiresAt: DateTime(now.year, now.month, now.day + validDays, 23, 59, 59),
        tier: tier,
        status: QuoteStatus.open,
      );
      await txn.insert(DatabaseSchema.tableQuotes, <String, Object?>{
        DatabaseSchema.columnCreatedAt: now.millisecondsSinceEpoch,
        DatabaseSchema.columnCustomerId: customer?.id,
        DatabaseSchema.columnExpiresAt: quote.expiresAt.millisecondsSinceEpoch,
        DatabaseSchema.columnId: quote.id,
        DatabaseSchema.columnLabel: label,
        DatabaseSchema.columnNumber: quote.number,
        DatabaseSchema.columnPayload: jsonEncode(payload),
        DatabaseSchema.columnStatus: quote.status.name,
        DatabaseSchema.columnTotalCents: quote.totalCents,
        DatabaseSchema.columnUpdatedAt: now.millisecondsSinceEpoch,
      });
      return quote;
    });
  }

  Future<void> setStatus(String id, QuoteStatus status) async {
    final Database db = await _source.open();
    await db.update(
      DatabaseSchema.tableQuotes,
      <String, Object?>{DatabaseSchema.columnStatus: status.name, DatabaseSchema.columnUpdatedAt: DateTime.now().millisecondsSinceEpoch},
      where: '${DatabaseSchema.columnId} = ?',
      whereArgs: <Object>[id],
    );
  }

  String _deviceLetter() {
    final String? raw = _preferences.getString(PreferencesSource.keyProfile);
    return raw == null ? 'A' : ShopProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>).deviceId;
  }

  Future<int> _lastSequence(DatabaseExecutor executor, String prefix) async {
    final List<Map<String, Object?>> rows = await executor.query(DatabaseSchema.tableQuotes, columns: <String>[DatabaseSchema.columnNumber], where: '${DatabaseSchema.columnNumber} LIKE ?', whereArgs: <Object>['$prefix%']);
    int last = 0;
    for (final Map<String, Object?> row in rows) {
      final int sequence = int.tryParse((row[DatabaseSchema.columnNumber] as String? ?? '').substring(prefix.length)) ?? 0;
      if (sequence > last) last = sequence;
    }
    return last;
  }

  Quote _toQuote(Map<String, Object?> row) {
    final Map<String, dynamic> payload = jsonDecode(row[DatabaseSchema.columnPayload] as String? ?? '{}') as Map<String, dynamic>;
    return Quote(
      totalCents: row[DatabaseSchema.columnTotalCents] as int? ?? 0,
      id: row[DatabaseSchema.columnId] as String,
      label: row[DatabaseSchema.columnLabel] as String? ?? '',
      number: row[DatabaseSchema.columnNumber] as String? ?? '',
      lines: (payload['lines'] as List<dynamic>? ?? <dynamic>[]).map((dynamic e) => CartLine.fromJson(e as Map<String, dynamic>)).toList(),
      customer: payload['customer'] == null ? null : Customer.fromJson(payload['customer'] as Map<String, dynamic>),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnExpiresAt] as int? ?? 0),
      tier: PriceTier.fromName(payload['tier'] as String? ?? ''),
      status: QuoteStatus.fromName(row[DatabaseSchema.columnStatus] as String? ?? ''),
    );
  }
}
