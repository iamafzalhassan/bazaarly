import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../data/repositories/sales_repository.dart';
import '../../../models/cart_line.dart';
import '../../../models/payment_method.dart';
import '../../../models/sale.dart';
import '../../../models/sale_kind.dart';
import '../../../models/sale_summary.dart';
import '../../../models/serial_record.dart';
import '../../../models/tax_mode.dart';
import '../../../models/tender.dart';
import '../../../printing/bill_text.dart';
import '../../../printing/print_outcome.dart';
import '../../counter/controller/counter_state.dart';

class BillsController extends AsyncNotifier<List<SaleSummary>> {
  bool get isCounterBusy {
    final CounterState counter = ref.read(counterControllerProvider);
    return !counter.isEmpty || counter.isExchange;
  }

  Future<Sale?> readSale(String id) => ref.read(salesRepositoryProvider).readSale(id);

  Future<Map<String, int>> returnedQuantities(String saleId) => ref.read(salesRepositoryProvider).returnedQuantities(saleId);

  Future<Set<String>> returnedSerials(String saleId) => ref.read(salesRepositoryProvider).returnedSerials(saleId);

  Future<List<SerialRecord>> findSerial(String serial) => ref.read(salesRepositoryProvider).findSerial(serial);

  Future<int> creditOwedCents(Sale original) async => original.customer == null ? 0 : max(0, original.creditCents - await ref.read(salesRepositoryProvider).refundedCreditCents(original.id));

  Future<Sale> recordReturn({required Sale original, required List<CartLine> lines, required PaymentMethod refundMethod}) async {
    final int creditOwed = refundMethod == PaymentMethod.credit ? await creditOwedCents(original) : 0;
    return _recordReturn(
      original: original,
      lines: lines,
      refundsOf: (int refundCents) => refundMethod == PaymentMethod.credit ? _accountRefunds(refundCents, creditOwed) : <Tender>[Tender(amountCents: refundCents, method: refundMethod)],
    );
  }

  Future<void> startExchange({required Sale original, required List<CartLine> lines}) async {
    final Sale pendingReturn = await _prepareReturn(
      lines: lines,
      number: '',
      original: original,
      refundsOf: (int refundCents) => <Tender>[Tender(amountCents: refundCents, reference: Sale.exchangeReference, method: PaymentMethod.cash)],
    );
    await ref.read(counterControllerProvider.notifier).startExchange(pendingReturn, creditOwedCents: await creditOwedCents(original));
  }

  Future<bool> sendOnWhatsApp(Sale sale) => ref.read(whatsAppSourceProvider).open(phone: sale.customer?.phone ?? '', text: BillText.forSale(ref.read(settingsControllerProvider), sale));

  Future<Sale?> voidSale(Sale original) async {
    final Map<String, int> returned = await ref.read(salesRepositoryProvider).returnedQuantities(original.id);
    final Set<String> returnedSerials = await ref.read(salesRepositoryProvider).returnedSerials(original.id);
    final List<CartLine> lines = <CartLine>[];
    for (final CartLine line in original.lines) {
      final String key = SalesRepository.returnKey(line.item?.id, line.description, line.unit.name);
      final int taken = min(returned[key] ?? 0, line.qtyMilli);
      returned[key] = (returned[key] ?? 0) - taken;
      if (line.qtyMilli - taken > 0) lines.add(line.copyWith(qtyMilli: line.qtyMilli - taken, serials: line.serials.where((String serial) => !returnedSerials.contains(serial)).toList()));
    }
    if (lines.isEmpty) return null;
    final int creditOwed = await creditOwedCents(original);
    final Sale sale = await _recordReturn(original: original, lines: lines, refundsOf: (int refundCents) => _accountRefunds(refundCents, creditOwed));
    logActivity(ref, 'VOID', '${original.number} VOIDED AS ${sale.number}');
    return sale;
  }

  Future<PrintOutcome> printSale(Sale sale) async => ref.read(billPrinterProvider).printSale(balanceCents: await accountBalanceFor(ref, sale), profile: ref.read(settingsControllerProvider), sale: sale);

  static List<Tender> _accountRefunds(int refundCents, int creditCents) {
    final int toAccountCents = min(refundCents, creditCents);
    return <Tender>[
      if (toAccountCents > 0) Tender(amountCents: toAccountCents, method: PaymentMethod.credit),
      if (toAccountCents < refundCents || refundCents == 0) Tender(amountCents: refundCents - toAccountCents, method: PaymentMethod.cash),
    ];
  }

  Future<Sale> _recordReturn({required Sale original, required List<CartLine> lines, required List<Tender> Function(int refundCents) refundsOf}) async {
    await ensureDayOpen(ref);
    final String number = await nextFreeBillNumber(ref);
    final Sale sale = await _prepareReturn(lines: lines, number: number, original: original, refundsOf: refundsOf);
    await ref.read(salesRepositoryProvider).record(sale);
    await ref.read(settingsRepositoryProvider).commitPendingBillNumber();
    final int creditCents = sale.creditCents;
    logActivity(ref, 'RETURN', '${sale.number} FOR ${original.number}: ${sale.totalCents.asAmount} ${creditCents == 0 ? 'CASH BACK' : (creditCents == sale.totalCents ? 'TO ACCOUNT' : '${creditCents.asAmount} TO ACCOUNT')}');
    refreshLedgers(ref);
    return sale;
  }

  Future<Sale> _prepareReturn({required String number, required Sale original, required List<CartLine> lines, required List<Tender> Function(int refundCents) refundsOf}) async {
    final int linesCents = lines.fold(0, (int sum, CartLine line) => sum + line.amountCents);
    final int proportional = original.subtotalCents == 0 ? linesCents : (linesCents * original.totalCents + original.subtotalCents ~/ 2) ~/ original.subtotalCents;
    final Map<String, int> returned = await ref.read(salesRepositoryProvider).returnedQuantities(original.id);
    final Map<String, int> sold = <String, int>{};
    for (final CartLine line in original.lines) {
      sold.update(SalesRepository.returnKey(line.item?.id, line.description, line.unit.name), (int qty) => qty + line.qtyMilli, ifAbsent: () => line.qtyMilli);
    }
    for (final CartLine line in lines) {
      returned.update(SalesRepository.returnKey(line.item?.id, line.description, line.unit.name), (int qty) => qty + line.qtyMilli, ifAbsent: () => line.qtyMilli);
    }
    final bool isFinal = sold.entries.every((MapEntry<String, int> entry) => (returned[entry.key] ?? 0) >= entry.value);
    final int remaining = max(0, original.totalCents - await ref.read(salesRepositoryProvider).refundedCents(original.id));
    final int refundCents = isFinal ? remaining : min(proportional, remaining);
    return Sale(
      discountCents: linesCents - refundCents,
      subtotalCents: linesCents,
      totalCents: refundCents,
      vatCents: ref.read(settingsControllerProvider).taxMode == TaxMode.vat ? Sale.vatOf(lines: lines, subtotalCents: linesCents, totalCents: refundCents) : 0,
      id: ref.read(salesRepositoryProvider).newId(),
      number: number,
      staffName: currentStaffName(ref),
      originalSaleId: original.id,
      lines: lines,
      tenders: refundsOf(refundCents),
      customer: original.customer,
      createdAt: DateTime.now(),
      tier: original.tier,
      kind: SaleKind.saleReturn,
    );
  }

  @override
  Future<List<SaleSummary>> build() => ref.read(salesRepositoryProvider).readHistory();
}
