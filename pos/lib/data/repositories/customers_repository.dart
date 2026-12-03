import 'package:sqflite/sqflite.dart';

import '../../models/aging.dart';
import '../../models/customer.dart';
import '../../models/customer_account.dart';
import '../../models/ledger_entry.dart';
import '../../models/ledger_kind.dart';
import '../../models/overdue_account.dart';
import '../../models/price_tier.dart';
import '../../models/tender.dart';
import '../queries/customers_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';
import 'ledger_writes.dart';

class CustomersRepository {
  final SqfliteSource _source;

  CustomersRepository(this._source);

  String newId() => LedgerWrites.newId();

  Future<List<CustomerAccount>> readAccounts() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(CustomersQueries.accounts);
    return rows.map((Map<String, Object?> row) => CustomerAccount(hasBouncedCheque: row['bounced'] == 1, balanceCents: row['balance'] as int? ?? 0, customer: toCustomer(row))).toList();
  }

  Future<int> readBalance(String customerId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(CustomersQueries.balance, <Object>[customerId]);
    return rows.first['balance'] as int? ?? 0;
  }

  Future<List<LedgerEntry>> readLedger(String customerId) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(CustomersQueries.ledger, <Object>[LedgerKind.bouncedCheque.name, customerId]);
    return rows.map(_toEntry).toList();
  }

  Future<List<OverdueAccount>> readOverdue(DateTime now) async {
    final Database db = await _source.open();
    final Map<String, CustomerAccount> owing = <String, CustomerAccount>{
      for (final CustomerAccount account in await readAccounts())
        if (account.balanceCents > 0 && !account.customer.isArchived) account.customer.id: account,
    };
    if (owing.isEmpty) return <OverdueAccount>[];
    final List<Map<String, Object?>> rows = await db.rawQuery(CustomersQueries.owingLedgers, <Object>[LedgerKind.bouncedCheque.name]);
    final Map<String, List<LedgerEntry>> entriesByCustomer = <String, List<LedgerEntry>>{};
    for (final Map<String, Object?> row in rows) {
      entriesByCustomer.putIfAbsent(row[DatabaseSchema.columnCustomerId] as String? ?? '', () => <LedgerEntry>[]).add(_toEntry(row));
    }
    final List<OverdueAccount> overdue = <OverdueAccount>[];
    for (final MapEntry<String, CustomerAccount> entry in owing.entries) {
      final Aging aging = Aging.from(entriesByCustomer[entry.key] ?? <LedgerEntry>[], now);
      if (aging.overdueCents <= 0) continue;
      overdue.add(OverdueAccount(overdueCents: aging.overdueCents, oldestDays: now.difference(aging.oldestOpenAt ?? now).inDays, account: entry.value));
    }
    return overdue..sort((OverdueAccount a, OverdueAccount b) => b.overdueCents.compareTo(a.overdueCents));
  }

  Future<void> writeOff(Customer customer, {required int amountCents, required String note}) async {
    final Database db = await _source.open();
    await db.transaction((Transaction txn) => LedgerWrites.entry(txn, amountCents: -amountCents, createdAt: DateTime.now().millisecondsSinceEpoch, customerId: customer.id, kind: LedgerKind.writeOff, note: note));
  }

  Future<void> save(Customer customer, {int openingBalanceCents = 0}) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      final Map<String, Object?> values = <String, Object?>{
        DatabaseSchema.columnAddress: customer.address,
        DatabaseSchema.columnCreditLimitCents: customer.creditLimitCents,
        DatabaseSchema.columnIsArchived: customer.isArchived ? 1 : 0,
        DatabaseSchema.columnName: customer.name,
        DatabaseSchema.columnPhone: customer.phone,
        DatabaseSchema.columnTier: customer.tier.name,
        DatabaseSchema.columnUpdatedAt: now,
      };
      final int updated = await txn.update(DatabaseSchema.tableCustomers, values, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[customer.id]);
      if (updated == 0) await txn.insert(DatabaseSchema.tableCustomers, <String, Object?>{...values, DatabaseSchema.columnCreatedAt: now, DatabaseSchema.columnId: customer.id});
      if (openingBalanceCents != 0) await LedgerWrites.entry(txn, amountCents: openingBalanceCents, createdAt: now, customerId: customer.id, kind: LedgerKind.opening, note: 'OPENING BALANCE');
    });
  }

  Future<void> receivePayment(Customer customer, Tender tender) async {
    final Database db = await _source.open();
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      await LedgerWrites.payment(txn, amountCents: tender.amountCents, createdAt: now, customerId: customer.id, tender: tender);
      final String? chequeId = await LedgerWrites.chequeIfAny(txn, createdAt: now, customerId: customer.id, customerName: customer.name, tender: tender);
      final String note = tender.detail.isEmpty ? tender.method.label.toUpperCase() : '${tender.method.label.toUpperCase()} ${tender.detail}';
      await LedgerWrites.entry(txn, amountCents: -tender.amountCents, chequeId: chequeId, createdAt: now, customerId: customer.id, kind: LedgerKind.payment, note: note);
    });
  }

  LedgerEntry _toEntry(Map<String, Object?> row) => LedgerEntry(
    amountCents: row[DatabaseSchema.columnAmountCents] as int? ?? 0,
    id: row[DatabaseSchema.columnId] as String,
    note: row[DatabaseSchema.columnNote] as String? ?? '',
    createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
    agedFrom: row['cheque_received_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(row['cheque_received_at'] as int),
    kind: LedgerKind.fromName(row[DatabaseSchema.columnKind] as String? ?? ''),
  );

  static Customer toCustomer(Map<String, Object?> row) => Customer(
    isArchived: row[DatabaseSchema.columnIsArchived] == 1,
    creditLimitCents: row[DatabaseSchema.columnCreditLimitCents] as int? ?? 0,
    address: row[DatabaseSchema.columnAddress] as String? ?? '',
    id: row[DatabaseSchema.columnId] as String,
    name: row[DatabaseSchema.columnName] as String? ?? '',
    phone: row[DatabaseSchema.columnPhone] as String? ?? '',
    tier: PriceTier.fromName(row[DatabaseSchema.columnTier] as String? ?? ''),
  );
}
