import 'package:intl/intl.dart';

import '../core/extensions/number_formatting.dart';
import '../models/cart_line.dart';
import '../models/catalogue_entry.dart';
import '../models/consignment_statement.dart';
import '../models/customer_account.dart';
import '../models/day_close.dart';
import '../models/day_summary.dart';
import '../models/item.dart';
import '../models/item_unit.dart';
import '../models/ledger_entry.dart';
import '../models/overdue_account.dart';
import '../models/payment_method.dart';
import '../models/purchase_line.dart';
import '../models/purchase_order.dart';
import '../models/quote.dart';
import '../models/repair_job.dart';
import '../models/repair_status.dart';
import '../models/sale.dart';
import '../models/shop_profile.dart';
import '../models/supplier.dart';
import '../models/tax_mode.dart';
import '../models/tender.dart';

abstract final class BillText {
  static const int _statementEntries = 15;

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy h:mm a');
  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _shortDate = DateFormat('dd MMM');

  static String forSale(ShopProfile profile, Sale sale) => <String>[
    '*${profile.name}*',
    '${_saleHeading(profile, sale)} ${sale.number}  ${_dateFormat.format(sale.createdAt)}',
    if (sale.customerName.isNotEmpty) 'For ${sale.customerName}',
    '',
    for (final CartLine line in sale.lines) _lineText(line, isExemptMarked: profile.taxMode.printsTaxInvoice && line.isVatExempt),
    '',
    if (sale.discountCents > 0) 'Discount: ${sale.discountCents.asLkr}',
    '*${sale.isReturn ? 'Refund' : 'Total'}: ${sale.totalCents.asLkr}*',
    if (profile.taxMode.printsTaxInvoice) 'VAT ${TaxMode.vatRatePercent}% included: ${sale.printableVatCents.asLkr}',
    if (profile.taxMode.printsTaxInvoice && sale.hasVatExemptLines) '* VAT exempt',
    for (final Tender tender in sale.tenders) '${_tenderLabel(tender, sale.isReturn)}: ${tender.amountCents.asLkr}',
    if (sale.changeCents > 0) 'Change: ${sale.changeCents.asLkr}',
    '',
    'Thank you. ${profile.printablePhones.join(' / ')}'.trim(),
  ].join('\n');

  static String forQuote(ShopProfile profile, Quote quote) => <String>[
    '*${profile.name}*',
    'Quotation ${quote.number}  ${_dateFormat.format(quote.createdAt)}',
    if (quote.customerName.isNotEmpty) 'For ${quote.customerName}',
    '',
    for (final CartLine line in quote.lines) _lineText(line, isExemptMarked: profile.taxMode.printsTaxInvoice && line.isVatExempt),
    '',
    '*Total: ${quote.totalCents.asLkr}*',
    if (profile.taxMode.printsTaxInvoice && quote.lines.any((CartLine line) => line.isVatExempt)) '* VAT exempt',
    'Valid until ${_dayFormat.format(quote.expiresAt)}',
    '',
    'Thank you. ${profile.printablePhones.join(' / ')}'.trim(),
  ].join('\n');

  static String forDay(ShopProfile profile, DaySummary summary) => <String>[
    '*${profile.name}*',
    'Day summary ${_dateFormat.format(summary.day)}',
    '',
    'Net sales: ${summary.netSalesCents.asLkr}',
    'Bills: ${summary.billCount}',
    if (summary.returnsCents > 0) 'Returns: ${summary.returnsCents.asLkr}',
    for (final MapEntry<PaymentMethod, int> entry in summary.byMethod.entries) '${entry.key == PaymentMethod.credit ? 'Sold on credit' : entry.key.label}: ${entry.value.asLkr}',
    'Expenses: ${summary.expensesCents.asLkr}',
    '*Cash in drawer should be: ${summary.expectedCashCents.asLkr}*',
    if (summary.cashUpAt != null) 'Counted: ${summary.cashCountedCents.asLkr}',
  ].join('\n');

  static String forDayClose(ShopProfile profile, DayClose close) => <String>[
    forDay(profile, close.summary),
    if (close.summary.cashUpAt != null && close.summary.cashUpExpectedCents != close.summary.expectedCashCents) 'Expected at count: ${close.summary.cashUpExpectedCents.asLkr}',
    if (close.summary.cashUpAt != null) close.summary.cashUpDifferenceCents < 0 ? 'Short: ${(-close.summary.cashUpDifferenceCents).asLkr}' : 'Over: ${close.summary.cashUpDifferenceCents.asLkr}',
    '',
    '*${close.number} closed ${_dateFormat.format(close.createdAt)}${close.staffName.isEmpty ? '' : ' by ${close.staffName}'}*',
  ].join('\n');

  static String forPurchaseOrder(ShopProfile profile, Supplier supplier, PurchaseOrder order) => <String>[
    '*${profile.name}*',
    'Purchase order ${order.number}  ${_dayFormat.format(order.createdAt)}',
    'To ${supplier.name}',
    '',
    for (final PurchaseLine line in order.lines) '${line.itemName}: ${line.qtyMilli.asQuantity} ${line.unitName}${line.unitCostCents > 0 ? ' @ ${line.unitCostCents.asAmount}' : ''}',
    if (order.note.isNotEmpty) ...<String>['', order.note],
    '',
    'Please confirm. ${profile.printablePhones.join(' / ')}'.trim(),
  ].join('\n');

  static String forConsignment(ShopProfile profile, Supplier supplier, ConsignmentStatement statement, String period) => <String>[
    '*${profile.name}*',
    'Consignment statement for ${supplier.name}',
    period,
    '',
    for (final ConsignmentStatementLine line in statement.lines)
      '${line.itemName}: received ${line.receivedMilli.asQuantity}, sold ${line.soldMilli.asQuantity} (${line.soldCents.asAmount}), returned ${line.returnedMilli.asQuantity}, left ${line.remainingMilli.asQuantity} ${line.unitName}',
    '',
    'Sold value: ${statement.soldCents.asLkr}',
    'Paid: ${statement.paidCents.asLkr}',
    '*Balance now: ${statement.balanceCents.asLkr}*',
  ].join('\n');

  static String forPriceList(ShopProfile profile, List<Item> items, {required bool isWholesale}) => <String>[
    '*${profile.name}*',
    '${isWholesale ? 'Wholesale' : 'Retail'} price list ${_shortDate.format(DateTime.now())}',
    '',
    for (final Item item in items)
      for (final ItemUnit unit in item.units) '${item.name} (${unit.name}): ${(isWholesale ? unit.wholesaleCents : unit.retailCents).asLkr}',
    '',
    profile.printablePhones.join(' / '),
  ].join('\n');

  static String forReorder(ShopProfile profile, List<CatalogueEntry> entries) =>
      <String>['*${profile.name}*', 'To order ${_shortDate.format(DateTime.now())}', '', for (final CatalogueEntry entry in entries) '${entry.item.name}: ${entry.stockMilli.asQuantity} ${entry.item.baseUnit.name} left'].join('\n');

  static String forStatement(ShopProfile profile, CustomerAccount account, List<LedgerEntry> entries) {
    final List<LedgerEntry> recent = entries.take(_statementEntries).toList().reversed.toList();
    final int broughtForwardCents = account.balanceCents - recent.fold(0, (int sum, LedgerEntry entry) => sum + entry.amountCents);
    final bool hasBroughtForward = entries.length > recent.length || broughtForwardCents != 0;
    int runningCents = broughtForwardCents;
    final List<String> rows = <String>[
      for (final LedgerEntry entry in recent)
        '${_shortDate.format(entry.createdAt)}  ${entry.kind.label}${entry.note.isEmpty ? '' : ' ${entry.note}'}  ${entry.isDebit ? '+' : '-'}${entry.amountCents.abs().asAmount}  = ${(runningCents += entry.amountCents).asAmount}',
    ];
    return <String>[
      '*${profile.name}*',
      'Account statement for ${account.customer.name}  ${_dayFormat.format(DateTime.now())}',
      '',
      if (hasBroughtForward) 'Brought forward  = ${broughtForwardCents.asAmount}',
      ...rows,
      '',
      account.balanceCents < 0 ? '*Advance with us: ${(-account.balanceCents).asLkr}*' : '*Balance due: ${account.balanceCents.asLkr}*',
      if (account.balanceCents > 0) 'Please settle at your earliest. ${profile.printablePhones.join(' / ')}'.trim() else 'Thank you. ${profile.printablePhones.join(' / ')}'.trim(),
    ].join('\n');
  }

  static String forReminder(ShopProfile profile, OverdueAccount overdue) => <String>[
    '*${profile.name}*',
    'Dear ${overdue.account.customer.name},',
    '',
    'This is a friendly reminder that ${overdue.overdueCents.asLkr} on your account is overdue, the oldest from ${overdue.oldestDays} days ago.',
    '*Total balance due: ${overdue.account.balanceCents.asLkr}*',
    '',
    'Please settle at your earliest. Thank you. ${profile.printablePhones.join(' / ')}'.trim(),
  ].join('\n');

  static String forRepair(ShopProfile profile, RepairJob job) => <String>[
    '*${profile.name}*',
    'Repair job ${job.number}  ${job.status.label}',
    job.device,
    '',
    if (job.status == RepairStatus.ready) 'Your device is ready to collect. Please bring the job slip.',
    if (job.status == RepairStatus.collected) 'Collected. Thank you.',
    if (job.status == RepairStatus.cancelled) 'The job is cancelled. Please collect your device with the job slip.',
    if (job.status == RepairStatus.returnedUnrepaired) 'Sorry, we could not repair this device. Please collect it with the job slip.',
    if (job.warrantyUntil != null) 'Repair warranty until ${_dayFormat.format(job.warrantyUntil!)}',
    if (!job.status.isClosed && job.estimateCents > 0) 'Estimate: ${job.estimateCents.asLkr}',
    if (job.advanceCents > 0) 'Advance paid: ${job.advanceCents.asLkr}',
    if (job.refundedCents > 0) 'Refunded to you: ${job.refundedCents.asLkr}',
    if (!job.status.isClosed && job.balanceCents > 0) '*Balance to pay: ${job.balanceCents.asLkr}*',
    '',
    profile.printablePhones.join(' / '),
  ].join('\n');

  static String _saleHeading(ShopProfile profile, Sale sale) {
    if (!sale.isReturn) return profile.taxMode.printsTaxInvoice ? 'Tax invoice' : 'Bill';
    return sale.tenders.any((Tender tender) => tender.method == PaymentMethod.credit) ? 'Credit note' : 'Return';
  }

  static String _tenderLabel(Tender tender, bool isReturn) {
    if (tender.reference.startsWith(Sale.exchangeReference)) return isReturn ? 'To exchange' : 'Exchange credit';
    if (isReturn) return tender.method == PaymentMethod.credit ? 'To account' : 'Paid back';
    if (tender.method == PaymentMethod.credit) return 'On credit';
    return tender.detail.isEmpty ? tender.method.label : '${tender.method.label} ${tender.detail}';
  }

  static String _lineText(CartLine line, {required bool isExemptMarked}) => <String>[
    isExemptMarked ? '${line.description} *' : line.description,
    '  ${line.qtyMilli.asQuantity} ${line.unit.name} x ${line.unitPriceCents.asAmount} = ${line.amountCents.asAmount}',
    if (line.serials.isNotEmpty) '  SN ${line.serials.join(', ')}',
    if (line.warrantyMonths > 0) '  Warranty ${line.warrantyMonths} months',
  ].join('\n');
}
