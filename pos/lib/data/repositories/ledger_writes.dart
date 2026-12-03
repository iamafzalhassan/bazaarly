import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../models/cheque_status.dart';
import '../../models/issued_cheque_status.dart';
import '../../models/ledger_kind.dart';
import '../../models/payment_method.dart';
import '../../models/tender.dart';
import '../sources/database_schema.dart';

abstract final class LedgerWrites {
  static const Uuid _uuid = Uuid();

  static String newId() => _uuid.v4();

  static Future<void> payment(Transaction txn, {required int amountCents, String? customerId, required int createdAt, String? saleId, required Tender tender}) => txn.insert(DatabaseSchema.tablePayments, <String, Object?>{
    DatabaseSchema.columnAmountCents: amountCents,
    DatabaseSchema.columnCreatedAt: createdAt,
    DatabaseSchema.columnCustomerId: customerId,
    DatabaseSchema.columnId: newId(),
    DatabaseSchema.columnMethod: tender.method.name,
    DatabaseSchema.columnReference: tender.detail,
    DatabaseSchema.columnSaleId: saleId,
  });

  static Future<String?> chequeIfAny(Transaction txn, {required int createdAt, String? customerId, required String customerName, String? saleId, required Tender tender}) async {
    if (tender.method != PaymentMethod.cheque) return null;
    final String chequeId = newId();
    await txn.insert(DatabaseSchema.tableCheques, <String, Object?>{
      DatabaseSchema.columnAmountCents: tender.amountCents,
      DatabaseSchema.columnBank: tender.bank,
      DatabaseSchema.columnChequeDate: (tender.chequeDate ?? DateTime.fromMillisecondsSinceEpoch(createdAt)).millisecondsSinceEpoch,
      DatabaseSchema.columnCreatedAt: createdAt,
      DatabaseSchema.columnCustomerId: customerId,
      DatabaseSchema.columnCustomerName: customerName,
      DatabaseSchema.columnId: chequeId,
      DatabaseSchema.columnNumber: tender.chequeNumber,
      DatabaseSchema.columnSaleId: saleId,
    });
    await chequeEvent(txn, chequeId: chequeId, createdAt: createdAt, status: ChequeStatus.holding);
    return chequeId;
  }

  static Future<void> chequeEvent(Transaction txn, {required String chequeId, required int createdAt, required ChequeStatus status}) =>
      txn.insert(DatabaseSchema.tableChequeEvents, <String, Object?>{DatabaseSchema.columnChequeId: chequeId, DatabaseSchema.columnCreatedAt: createdAt, DatabaseSchema.columnId: newId(), DatabaseSchema.columnStatus: status.name});

  static Future<void> entry(Transaction txn, {required int amountCents, String? chequeId, required int createdAt, required String customerId, required LedgerKind kind, required String note, String? saleId}) =>
      txn.insert(DatabaseSchema.tableCustomerEntries, <String, Object?>{
        DatabaseSchema.columnAmountCents: amountCents,
        DatabaseSchema.columnChequeId: chequeId,
        DatabaseSchema.columnCreatedAt: createdAt,
        DatabaseSchema.columnCustomerId: customerId,
        DatabaseSchema.columnId: newId(),
        DatabaseSchema.columnKind: kind.name,
        DatabaseSchema.columnNote: note,
        DatabaseSchema.columnSaleId: saleId,
      });

  static Future<void> issuedChequeEvent(Transaction txn, {required String chequeId, required int createdAt, required IssuedChequeStatus status}) =>
      txn.insert(DatabaseSchema.tableIssuedChequeEvents, <String, Object?>{DatabaseSchema.columnChequeId: chequeId, DatabaseSchema.columnCreatedAt: createdAt, DatabaseSchema.columnId: newId(), DatabaseSchema.columnStatus: status.name});
}
