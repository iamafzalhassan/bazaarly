import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/customer.dart';
import '../../../models/customer_account.dart';
import '../../../models/ledger_entry.dart';
import '../../../models/overdue_account.dart';
import '../../../models/staff_role.dart';
import '../../../models/tender.dart';
import '../../../printing/bill_text.dart';
import '../../../printing/print_outcome.dart';

class CustomersController extends AsyncNotifier<List<CustomerAccount>> {
  String newId() => ref.read(customersRepositoryProvider).newId();

  Future<List<LedgerEntry>> readLedger(String customerId) => ref.read(customersRepositoryProvider).readLedger(customerId);

  Future<CustomerAccount> save(Customer customer, {int openingBalanceCents = 0}) async {
    await ref.read(customersRepositoryProvider).save(customer, openingBalanceCents: openingBalanceCents);
    ref.invalidate(ledgerProvider(customer.id));
    return _reloadFor(customer.id);
  }

  Future<CustomerAccount> receivePayment(Customer customer, Tender tender) async {
    await ensureDayOpen(ref);
    await ref.read(customersRepositoryProvider).receivePayment(customer, tender);
    logActivity(ref, 'PAYMENT RECEIVED', '${customer.name} ${tender.method.label.toUpperCase()} ${tender.amountCents.asLkr}');
    refreshLedgers(ref);
    return _reloadFor(customer.id);
  }

  Future<CustomerAccount> writeOff(Customer customer, {required int amountCents, required String note}) async {
    if (!(ref.read(ownerSessionControllerProvider)?.role.canReach(StaffRole.owner) ?? false)) throw StateError('Only the owner can write off a bad debt');
    await ref.read(customersRepositoryProvider).writeOff(customer, amountCents: amountCents, note: note);
    logActivity(ref, 'BAD DEBT WRITTEN OFF', '${customer.name} ${amountCents.asAmount} $note'.trim());
    refreshLedgers(ref);
    return _reloadFor(customer.id);
  }

  Future<List<OverdueAccount>> readOverdue() => ref.read(customersRepositoryProvider).readOverdue(DateTime.now());

  Future<bool> sendReminder(OverdueAccount overdue) async {
    final bool isOpened = await ref.read(whatsAppSourceProvider).open(phone: overdue.account.customer.phone, text: BillText.forReminder(ref.read(settingsControllerProvider), overdue));
    if (isOpened) logActivity(ref, 'OVERDUE REMINDER', '${overdue.account.customer.name} ${overdue.overdueCents.asAmount}');
    return isOpened;
  }

  Future<PrintOutcome> printReceipt(CustomerAccount account, Tender tender, DateTime receivedAt) =>
      ref.read(billPrinterProvider).printReceipt(account: account, profile: ref.read(settingsControllerProvider), receivedAt: receivedAt, tender: tender);

  Future<PrintOutcome> printStatement(CustomerAccount account, List<LedgerEntry> entries) => ref.read(billPrinterProvider).printStatement(account: account, entries: entries, profile: ref.read(settingsControllerProvider));

  Future<bool> sendStatement(CustomerAccount account, List<LedgerEntry> entries) => ref.read(whatsAppSourceProvider).open(phone: account.customer.phone, text: BillText.forStatement(ref.read(settingsControllerProvider), account, entries));

  Future<CustomerAccount> _reloadFor(String customerId) async {
    final List<CustomerAccount> accounts = await ref.read(customersRepositoryProvider).readAccounts();
    state = AsyncData<List<CustomerAccount>>(accounts);
    return accounts.firstWhere((CustomerAccount account) => account.customer.id == customerId);
  }

  @override
  Future<List<CustomerAccount>> build() => ref.read(customersRepositoryProvider).readAccounts();
}
