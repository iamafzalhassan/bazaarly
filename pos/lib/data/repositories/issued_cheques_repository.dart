import 'package:sqflite/sqflite.dart';

import '../../models/issued_cheque.dart';
import '../../models/issued_cheque_status.dart';
import '../../models/ledger_kind.dart';
import '../queries/issued_cheques_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'ledger_writes.dart';
import 'suppliers_repository.dart';

class IssuedChequesRepository {
  final SqfliteSource _source;

  IssuedChequesRepository(this._source);

  Future<List<IssuedCheque>> readAll() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(IssuedChequesQueries.all);
    return rows
        .map(
          (Map<String, Object?> row) => IssuedCheque(
            amountCents: row[DatabaseSchema.columnAmountCents] as int? ?? 0,
            bank: row[DatabaseSchema.columnBank] as String? ?? '',
            id: row[DatabaseSchema.columnId] as String,
            number: row[DatabaseSchema.columnNumber] as String? ?? '',
            supplierId: row[DatabaseSchema.columnSupplierId] as String? ?? '',
            supplierName: row[DatabaseSchema.columnCustomerName] as String? ?? '',
            chequeDate: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnChequeDate] as int? ?? 0),
            createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
            updatedAt: DateTime.fromMillisecondsSinceEpoch(row['current_at'] as int? ?? 0),
            status: IssuedChequeStatus.fromName(row['current_status'] as String? ?? ''),
          ),
        )
        .toList();
  }

  Future<void> setStatus(IssuedCheque cheque, IssuedChequeStatus status) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.rawQuery(IssuedChequesQueries.byId, <Object>[cheque.id]);
      if (rows.isEmpty) throw StateError('Cheque ${cheque.number} is missing');
      final IssuedChequeStatus current = IssuedChequeStatus.fromName(rows.first['current_status'] as String? ?? '');
      if (!current.canMoveTo(status)) throw StateError('Cheque is already ${current.name}');
      await LedgerWrites.issuedChequeEvent(txn, chequeId: cheque.id, createdAt: now, status: status);
      if (status == IssuedChequeStatus.bounced && cheque.supplierId.isNotEmpty) {
        await SuppliersRepository.entry(txn, amountCents: cheque.amountCents, createdAt: now, kind: LedgerKind.bouncedCheque, note: '${cheque.bank} ${cheque.number}'.trim(), supplierId: cheque.supplierId);
      }
    });
  }
}
