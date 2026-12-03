import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/cart_line.dart';
import '../../../models/customer.dart';
import '../../../models/customer_account.dart';
import '../../../models/held_bill.dart';
import '../../../models/item.dart';
import '../../../models/payment_method.dart';
import '../../../models/price_tier.dart';
import '../../../models/quote.dart';
import '../../../models/sale.dart';
import '../../../models/sale_kind.dart';
import '../../../models/serial_sold_exception.dart';
import '../../../models/tax_mode.dart';
import '../../../models/tender.dart';
import '../../../printing/print_outcome.dart';
import 'counter_state.dart';
import 'quotes_providers.dart';

class CounterController extends Notifier<CounterState> {
  String get pendingBillNumber => ref.read(settingsRepositoryProvider).billNumberAfter(state.isExchange ? 1 : 0);

  void addItem(Item item) {
    final int index = state.lines.indexWhere((CartLine line) => line.isSameAs(item, item.baseUnit) && !line.isPriceOverridden && line.serials.isEmpty);
    if (index < 0) {
      state = state.copyWith(lines: <CartLine>[...state.lines, CartLine.forItem(item, item.baseUnit, state.tier, milliPerUnit)]);
      return;
    }
    final CartLine existing = state.lines[index];
    replaceLine(index, existing.copyWith(qtyMilli: existing.qtyMilli + milliPerUnit));
  }

  void replaceLine(int index, CartLine line) {
    final CartLine previous = state.lines[index];
    final Item? item = line.item;
    if (item != null && line.isPriceOverridden && line.unitPriceCents < state.tier.priceOf(line.unit) && line.unitPriceCents != previous.unitPriceCents) {
      logActivity(ref, 'BARGAINED PRICE', '${item.name}: ${state.tier.priceOf(line.unit).asAmount} TO ${line.unitPriceCents.asAmount} PER ${line.unit.name}');
    }
    state = state.copyWith(lines: <CartLine>[...state.lines]..[index] = line);
  }

  void addQuickSale(String description, int amountCents) => state = state.copyWith(lines: <CartLine>[...state.lines, CartLine.quickSale(description, amountCents)]);

  void removeLine(int index) {
    final CartLine line = state.lines[index];
    logActivity(ref, 'REMOVED LINE', '${line.description}  ${line.qtyMilli.asQuantity} ${line.unit.name}  ${line.amountCents.asAmount}');
    state = state.copyWith(lines: <CartLine>[...state.lines]..removeAt(index));
  }

  void increaseLine(int index) {
    final CartLine line = state.lines[index];
    replaceLine(index, line.copyWith(qtyMilli: line.qtyMilli + _stepOf(line)));
  }

  void decreaseLine(int index) {
    final CartLine line = state.lines[index];
    final int step = _stepOf(line);
    line.qtyMilli <= step ? removeLine(index) : replaceLine(index, line.copyWith(qtyMilli: line.qtyMilli - step));
  }

  void setAccount(CustomerAccount? account) {
    state = state.withAccount(account);
    if (account != null) setTier(account.customer.tier);
  }

  void setTier(PriceTier tier) => state = state.copyWith(lines: state.lines.map((CartLine line) => line.repriced(tier)).toList(), tier: tier);

  void clear() {
    if (!state.isEmpty) logActivity(ref, 'CLEARED BILL', '${state.lines.length} LINES  ${state.subtotalCents.asAmount}');
    _reset();
  }

  Future<String?> serialProblem(List<String> serials) async {
    final SerialSoldException? sold = await ref.read(salesRepositoryProvider).soldSerial(serials);
    return sold?.message;
  }

  Future<void> hold(String label) async {
    final HeldBill bill = HeldBill(id: ref.read(heldBillsRepositoryProvider).newId(), label: label, lines: state.lines, customer: state.account?.customer, createdAt: DateTime.now(), tier: state.tier);
    await ref.read(heldBillsControllerProvider.notifier).save(bill);
    _reset();
  }

  Future<void> resume(HeldBill bill) async {
    final CustomerAccount? account = await _accountFor(bill.customer);
    if (!state.isEmpty) return;
    state = CounterState(lines: bill.lines, account: account, tier: bill.tier, lastSale: state.lastSale);
    await ref.read(heldBillsControllerProvider.notifier).delete(bill.id);
  }

  Future<Quote> saveQuote({required String label, required int validDays}) async {
    final Quote quote = await ref.read(quotesControllerProvider.notifier).create(label: label, lines: state.lines, customer: state.account?.customer, validDays: validDays, tier: state.tier);
    _reset();
    return quote;
  }

  Future<bool> reopenQuote(Quote quote) async {
    final CustomerAccount? account = await _accountFor(quote.customer);
    if (!state.isEmpty || state.isExchange) return false;
    state = CounterState(lines: quote.lines, account: account, tier: quote.tier, quote: quote, lastSale: state.lastSale);
    return true;
  }

  Future<void> startExchange(Sale pendingReturn, {int creditOwedCents = 0}) async {
    final CustomerAccount? account = await _accountFor(pendingReturn.customer);
    state = CounterState(exchangeCreditOwedCents: creditOwedCents, lines: const <CartLine>[], account: account, tier: pendingReturn.tier, exchange: pendingReturn, lastSale: state.lastSale);
  }

  void cancelExchange() {
    if (state.isExchange) _reset();
  }

  Future<({Sale? returnSale, Sale sale})> charge({required int discountCents, required String note, required List<Tender> tenders}) async {
    final int subtotal = state.subtotalCents;
    if (state.isEmpty || discountCents < 0 || discountCents >= subtotal || state.firstLineNeedingSerials >= 0 || state.duplicateSerial != null) throw StateError('The bill cannot be charged');
    await ensureDayOpen(ref);
    final Sale? exchange = state.exchange;
    final Quote? quote = state.quote;
    final String firstNumber = await nextFreeBillNumber(ref);
    final int skipped = exchange == null ? 0 : await _nextFreeSkip();
    final int total = subtotal - discountCents;
    final int toAccountCents = state.exchangeToAccountCents(total);
    final Sale? returnSale = exchange?.stamped(createdAt: DateTime.now().subtract(const Duration(milliseconds: 1)), number: firstNumber, tenders: _exchangeRefunds(exchange.totalCents, toAccountCents));
    final String number = ref.read(settingsRepositoryProvider).billNumberAfter(skipped);
    final Sale sale = Sale(
      discountCents: discountCents,
      subtotalCents: subtotal,
      totalCents: total,
      vatCents: ref.read(settingsControllerProvider).taxMode == TaxMode.vat ? Sale.vatOf(lines: state.lines, subtotalCents: subtotal, totalCents: total) : 0,
      id: ref.read(salesRepositoryProvider).newId(),
      note: note,
      number: number,
      staffName: currentStaffName(ref),
      lines: state.lines,
      tenders: <Tender>[
        if (returnSale != null) Tender(amountCents: returnSale.totalCents - toAccountCents, reference: '${Sale.exchangeReference} ${returnSale.number}', method: PaymentMethod.cash),
        ...tenders,
      ],
      customer: state.account?.customer,
      createdAt: DateTime.now(),
      tier: state.tier,
      kind: SaleKind.sale,
    );
    returnSale == null ? await ref.read(salesRepositoryProvider).record(sale) : await ref.read(salesRepositoryProvider).recordExchange(returnSale: returnSale, sale: sale);
    await ref.read(settingsRepositoryProvider).commitBillNumbers(skipped + 1);
    if (discountCents > 0) logActivity(ref, 'DISCOUNT', '${sale.number}: ${discountCents.asAmount} OFF ${subtotal.asAmount}');
    if (returnSale != null) logActivity(ref, 'EXCHANGE', '${returnSale.number} FOR ${sale.number}: ${returnSale.totalCents.asAmount} CREDIT${toAccountCents > 0 ? ', ${toAccountCents.asAmount} TO ACCOUNT' : ''}');
    if (quote != null) await ref.read(quotesControllerProvider.notifier).markConverted(quote.id);
    refreshLedgers(ref);
    state = CounterState(lines: const <CartLine>[], tier: PriceTier.retail, lastSale: sale);
    return (returnSale: returnSale, sale: sale);
  }

  Future<PrintOutcome> printQuote() {
    final int subtotal = state.subtotalCents;
    final Sale quote = Sale(
      discountCents: 0,
      subtotalCents: subtotal,
      totalCents: subtotal,
      vatCents: ref.read(settingsControllerProvider).taxMode == TaxMode.vat ? Sale.vatOf(lines: state.lines, subtotalCents: subtotal, totalCents: subtotal) : 0,
      id: '',
      number: 'QUOTE',
      lines: state.lines,
      tenders: const <Tender>[],
      customer: state.account?.customer,
      createdAt: DateTime.now(),
      tier: state.tier,
      kind: SaleKind.sale,
    );
    return ref.read(billPrinterProvider).printQuote(profile: ref.read(settingsControllerProvider), sale: quote);
  }

  Future<PrintOutcome> printSale(Sale sale) async => ref.read(billPrinterProvider).printSale(balanceCents: await accountBalanceFor(ref, sale), profile: ref.read(settingsControllerProvider), sale: sale);

  int _stepOf(CartLine line) {
    final int factor = line.unit.factor;
    return line.item?.isDecimal == true && factor > 1 && milliPerUnit % factor == 0 ? milliPerUnit ~/ factor : milliPerUnit;
  }

  Future<CustomerAccount?> _accountFor(Customer? customer) async {
    if (customer == null) return null;
    final List<CustomerAccount> accounts = await ref.read(customersControllerProvider.future);
    return accounts.where((CustomerAccount candidate) => candidate.customer.id == customer.id).firstOrNull;
  }

  Future<int> _nextFreeSkip() async {
    int skipped = 1;
    while (await ref.read(salesRepositoryProvider).isNumberTaken(ref.read(settingsRepositoryProvider).billNumberAfter(skipped))) {
      skipped++;
    }
    return skipped;
  }

  List<Tender> _exchangeRefunds(int refundCents, int toAccountCents) => <Tender>[
    Tender(amountCents: refundCents - toAccountCents, reference: Sale.exchangeReference, method: PaymentMethod.cash),
    if (toAccountCents > 0) Tender(amountCents: toAccountCents, method: PaymentMethod.credit),
  ];

  void _reset() => state = CounterState(lines: const <CartLine>[], tier: PriceTier.retail, lastSale: state.lastSale);

  @override
  CounterState build() => CounterState.empty;
}
