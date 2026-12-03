import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/csv/csv_codec.dart';
import '../../../models/activity_entry.dart';
import '../../../models/item_profit.dart';
import '../../../models/payment_method.dart';
import '../../../models/report.dart';
import '../../../models/report_period.dart';
import '../../../models/sale_kind.dart';
import '../../../models/stock_health.dart';

final AutoDisposeFutureProviderFamily<Report, ReportRange> rangeReportProvider = FutureProvider.autoDispose.family<Report, ReportRange>(
  (Ref ref, ReportRange range) => ref.read(reportsRepositoryProvider).read(from: range.from, to: range.to),
);

final AutoDisposeFutureProviderFamily<List<ActivityEntry>, ReportRange> rangeActivityProvider = FutureProvider.autoDispose.family<List<ActivityEntry>, ReportRange>(
  (Ref ref, ReportRange range) => ref.read(staffRepositoryProvider).readActivity(from: range.from, to: range.to),
);

final AutoDisposeFutureProviderFamily<List<ItemProfit>, ReportRange> itemProfitProvider = FutureProvider.autoDispose.family<List<ItemProfit>, ReportRange>(
  (Ref ref, ReportRange range) => ref.read(reportsRepositoryProvider).readItemProfit(from: range.from, to: range.to),
);

final AutoDisposeFutureProvider<List<StockHealth>> stockHealthProvider = FutureProvider.autoDispose<List<StockHealth>>((Ref ref) => ref.read(reportsRepositoryProvider).readStockHealth(DateTime.now()));

final NotifierProvider<ReportsExportController, bool> reportsExportControllerProvider = NotifierProvider<ReportsExportController, bool>(ReportsExportController.new);

class ReportsExportController extends Notifier<bool> {
  static final DateFormat _dayFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  Future<String?> exportReport(ReportRange range, Report report) async {
    final List<List<Object?>> rows = <List<Object?>>[
      <Object?>['BAZAARLY REPORT', ref.read(settingsControllerProvider).name],
      <Object?>['FROM', _dayFormat.format(range.from)],
      <Object?>['TO', _dayFormat.format(range.lastDay)],
      <Object?>[],
      <Object?>['SUMMARY', 'VALUE'],
      <Object?>['NET SALES', CsvCodec.cents(report.netSalesCents)],
      <Object?>['SOLD', CsvCodec.cents(report.salesCents)],
      <Object?>['DISCOUNTS GIVEN', CsvCodec.cents(report.discountCents)],
      <Object?>['RETURNS', CsvCodec.cents(report.returnsCents)],
      <Object?>['VAT INSIDE NET SALES', CsvCodec.cents(report.vatCents)],
      <Object?>['BILLS', report.billCount],
      <Object?>['AVERAGE BILL', CsvCodec.cents(report.averageBillCents)],
      <Object?>['PROFIT', CsvCodec.cents(report.profitCents)],
      <Object?>['EXPENSES', CsvCodec.cents(report.expensesCents)],
      <Object?>['BAD DEBTS WRITTEN OFF', CsvCodec.cents(report.badDebtCents)],
      <Object?>['AFTER EXPENSES', CsvCodec.cents(report.netAfterExpensesCents)],
      <Object?>['CUSTOMERS OWE YOU NOW', CsvCodec.cents(report.owedCents)],
      <Object?>['TURNOVER LAST 12 MONTHS', CsvCodec.cents(report.yearSalesCents)],
      <Object?>['LINES WITHOUT COST', report.linesWithoutCost],
      <Object?>[],
      <Object?>['DAY', 'BILLS', 'SOLD', 'RETURNS', 'NET'],
      for (final DaySales day in report.byDay) <Object?>[_dayFormat.format(day.day), day.billCount, CsvCodec.cents(day.salesCents), CsvCodec.cents(day.returnsCents), CsvCodec.cents(day.salesCents - day.returnsCents)],
      <Object?>[],
      <Object?>['MONEY IN BY METHOD', 'AMOUNT'],
      for (final PaymentMethod method in PaymentMethod.values)
        if (report.byMethod.containsKey(method)) <Object?>[method == PaymentMethod.credit ? 'SOLD ON CREDIT' : method.label.toUpperCase(), CsvCodec.cents(report.byMethod[method] ?? 0)],
      <Object?>[],
      <Object?>['SALES BY STAFF', 'AMOUNT'],
      for (final MapEntry<String, int> entry in report.byStaff.entries) <Object?>[entry.key, CsvCodec.cents(entry.value)],
      <Object?>[],
      <Object?>['TOP ITEMS', 'UNIT', 'QTY', 'AMOUNT'],
      for (final TopItem item in report.topItems) <Object?>[item.description, item.unitName, CsvCodec.milli(item.qtyMilli), CsvCodec.cents(item.amountCents)],
    ];
    return _save('report', range, rows);
  }

  Future<String?> exportItemProfit(ReportRange range, List<ItemProfit> profits) => _save('profit-by-item', range, <List<Object?>>[
    <Object?>['ITEM', 'QTY', 'UNIT', 'SALES EXCLUDING VAT', 'COST', 'PROFIT', 'MARGIN %', 'LINES WITHOUT COST'],
    for (final ItemProfit profit in profits)
      <Object?>[profit.name, CsvCodec.milli(profit.qtyMilli), profit.unitName, CsvCodec.cents(profit.revenueCents), CsvCodec.cents(profit.costCents), CsvCodec.cents(profit.profitCents), profit.marginPercent, profit.linesWithoutCost],
  ]);

  Future<String?> exportStockHealth(List<StockHealth> items) => _save('stock-health', ReportRange.of(ReportPeriod.today, DateTime.now()), <List<Object?>>[
    <Object?>['ITEM', 'KIND', 'IN STOCK', 'UNIT', 'SOLD LAST 90 DAYS', 'LAST SOLD', 'VALUE AT COST'],
    for (final StockHealth item in items)
      <Object?>[
        item.name,
        item.kind.label.toUpperCase(),
        CsvCodec.milli(item.stockMilli),
        item.unitName,
        CsvCodec.milli(item.soldMilli),
        item.lastSoldAt == null ? 'NEVER' : _dayFormat.format(item.lastSoldAt!),
        CsvCodec.cents(item.valueCents),
      ],
  ]);

  Future<String?> exportSales(ReportRange range) async {
    final List<BillRow> bills = await ref.read(reportsRepositoryProvider).readBills(from: range.from, to: range.to);
    final List<List<Object?>> rows = <List<Object?>>[
      <Object?>['NUMBER', 'DATE', 'TIME', 'CUSTOMER', 'STAFF', 'KIND', 'TOTAL', 'VAT', for (final PaymentMethod method in PaymentMethod.values) method.label.toUpperCase()],
      for (final BillRow bill in bills)
        <Object?>[
          bill.number,
          _dayFormat.format(bill.createdAt),
          _timeFormat.format(bill.createdAt),
          bill.customerName,
          bill.staffName,
          bill.kind.label.toUpperCase(),
          CsvCodec.cents(bill.kind == SaleKind.saleReturn ? -bill.totalCents : bill.totalCents),
          CsvCodec.cents(bill.kind == SaleKind.saleReturn ? -bill.vatCents : bill.vatCents),
          for (final PaymentMethod method in PaymentMethod.values) bill.paidByMethod.containsKey(method) ? CsvCodec.cents(bill.paidByMethod[method] ?? 0) : '',
        ],
    ];
    return _save('sales', range, rows);
  }

  Future<String?> _save(String kind, ReportRange range, List<List<Object?>> rows) async {
    state = true;
    try {
      return await ref.read(fileExportSourceProvider).saveCsv(csv: await CsvCodec.encodeInBackground(rows), fileName: 'bazaarly-$kind-${_dayFormat.format(range.from)}-to-${_dayFormat.format(range.lastDay)}.csv');
    } finally {
      state = false;
    }
  }

  @override
  bool build() => false;
}
