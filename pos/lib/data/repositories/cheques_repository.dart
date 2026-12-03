import 'package:sqflite/sqflite.dart';

import '../../models/cheque.dart';
import '../../models/cheque_status.dart';
import '../../models/ledger_kind.dart';
import '../queries/cheques_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'ledger_writes.dart';

class ChequesRepository {
  final SqfliteSource _source;

  ChequesRepository(this._source);

  Future<List<Cheque>> readAll() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(ChequesQueries.all);
    return rows
        .map(
          (Map<String, Object?> row) => Cheque(
            amountCents: row[DatabaseSchema.columnAmountCents] as int? ?? 0,
            bank: row[DatabaseSchema.columnBank] as String? ?? '',
            customerName: row[DatabaseSchema.columnCustomerName] as String? ?? '',
            id: row[DatabaseSchema.columnId] as String,
            number: row[DatabaseSchema.columnNumber] as String? ?? '',
            customerId: row[DatabaseSchema.columnCustomerId] as String?,
            chequeDate: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnChequeDate] as int? ?? 0),
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            status: ChequeStatus.fromName(row[DatabaseSchema.columnStatus] as String? ?? ''),
          ),
        )
        .toList();
  }

  Future<void> setStatus(Cheque cheque, ChequeStatus status) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    final String? customerId = cheque.customerId;
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> latest = await txn.query(
        DatabaseSchema.tableChequeEvents,
        columns: <String>[DatabaseSchema.columnStatus],
        limit: 1,
        orderBy: '${DatabaseSchema.columnCreatedAt} DESC',
        where: '${DatabaseSchema.columnChequeId} = ?',
        whereArgs: <Object>[cheque.id],
      );
      final ChequeStatus current = latest.isEmpty ? ChequeStatus.holding : ChequeStatus.fromName(latest.first[DatabaseSchema.columnStatus] as String? ?? '');
      final bool isAllowed = switch (current) {
        ChequeStatus.holding => status == ChequeStatus.deposited || status == ChequeStatus.bounced,
        ChequeStatus.deposited => status == ChequeStatus.cleared || status == ChequeStatus.bounced,
        ChequeStatus.cleared || ChequeStatus.bounced => false,
      };
      if (!isAllowed) throw StateError('Cheque is already ${current.name}');
      await LedgerWrites.chequeEvent(txn, chequeId: cheque.id, createdAt: now, status: status);
      if (status == ChequeStatus.bounced && customerId != null) {
        await LedgerWrites.entry(txn, amountCents: cheque.amountCents, chequeId: cheque.id, createdAt: now, customerId: customerId, kind: LedgerKind.bouncedCheque, note: '${cheque.bank} ${cheque.number}'.trim());
      }
    });
  }
}
