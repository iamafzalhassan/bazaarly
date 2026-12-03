import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/item_profit.dart';
import '../../models/item_unit.dart';
import '../../models/ledger_kind.dart';
import '../../models/payment_method.dart';
import '../../models/report.dart';
import '../../models/sale_kind.dart';
import '../../models/stock_health.dart';
import '../queries/reports_queries.dart';
import '../sources/database_schema.dart';
import '../sources/sqflite_source.dart';

class ReportsRepository {
  final SqfliteSource _source;

  ReportsRepository(this._source);

  Future<Report> read({required DateTime from, required DateTime to}) async {
    final Database db = await _source.open();
    final List<Object> range = <Object>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch];
    final List<Map<String, Object?>> sales = await db.rawQuery(ReportsQueries.sales, range);
    final List<Map<String, Object?>> profit = await db.rawQuery(ReportsQueries.profit, range);
    final List<Map<String, Object?>> top = await db.rawQuery(ReportsQueries.topItems, <Object>[...range, SaleKind.sale.name]);
    final List<Map<String, Object?>> methods = await db.rawQuery(ReportsQueries.methods, range);
    final List<Map<String, Object?>> staff = await db.rawQuery(ReportsQueries.staff, <Object>[...range, SaleKind.sale.name]);
    final List<Map<String, Object?>> expenses = await db.rawQuery(ReportsQueries.expenses, range);
    final List<Map<String, Object?>> writtenOff = await db.rawQuery(ReportsQueries.writtenOff, <Object>[...range, LedgerKind.writeOff.name]);
    final List<Map<String, Object?>> owed = await db.rawQuery(ReportsQueries.owed);
    final DateTime yearStart = DateTime(to.year - 1, to.month, to.day);
    final List<Map<String, Object?>> year = await db.rawQuery(ReportsQueries.yearSales, <Object>[SaleKind.sale.name, yearStart.millisecondsSinceEpoch, to.millisecondsSinceEpoch]);
    final List<Map<String, Object?>> days = await db.rawQuery(ReportsQueries.days, <Object>[SaleKind.sale.name, SaleKind.sale.name, SaleKind.sale.name, ...range]);
    int pick(List<Map<String, Object?>> rows, SaleKind kind, String column) =>
        rows.where((Map<String, Object?> row) => row[DatabaseSchema.columnKind] == kind.name).fold(0, (int sum, Map<String, Object?> row) => sum + (row[column] as int? ?? 0));
    return Report(
      badDebtCents: writtenOff.first['total'] as int? ?? 0,
      billCount: pick(sales, SaleKind.sale, 'bills'),
      discountCents: pick(sales, SaleKind.sale, 'discount'),
      expensesCents: expenses.first['total'] as int? ?? 0,
      linesWithoutCost: pick(profit, SaleKind.sale, 'missing'),
      owedCents: owed.first['total'] as int? ?? 0,
      profitCents:
          pick(profit, SaleKind.sale, 'margin') -
          pick(sales, SaleKind.sale, 'discount') -
          pick(profit, SaleKind.sale, 'vat_share') -
          pick(profit, SaleKind.saleReturn, 'margin') +
          pick(sales, SaleKind.saleReturn, 'discount') +
          pick(profit, SaleKind.saleReturn, 'vat_share'),
      returnsCents: pick(sales, SaleKind.saleReturn, 'total'),
      salesCents: pick(sales, SaleKind.sale, 'total'),
      vatCents: pick(sales, SaleKind.sale, 'vat') - pick(sales, SaleKind.saleReturn, 'vat'),
      yearSalesCents: year.first['total'] as int? ?? 0,
      byDay: <DaySales>[
        for (final Map<String, Object?> row in days)
          DaySales(billCount: row['bills'] as int? ?? 0, returnsCents: row['returned'] as int? ?? 0, salesCents: row['sold'] as int? ?? 0, day: DateTime.tryParse(row['day'] as String? ?? '') ?? from),
      ],
      topItems: <TopItem>[
        for (final Map<String, Object?> row in top)
          TopItem(amountCents: row['amount'] as int? ?? 0, qtyMilli: row['qty'] as int? ?? 0, description: row[DatabaseSchema.columnDescription] as String? ?? '', unitName: row[DatabaseSchema.columnUnitName] as String? ?? ''),
      ],
      byMethod: <PaymentMethod, int>{for (final Map<String, Object?> row in methods) PaymentMethod.fromName(row[DatabaseSchema.columnMethod] as String? ?? ''): row['total'] as int? ?? 0},
      byStaff: <String, int>{for (final Map<String, Object?> row in staff) (row[DatabaseSchema.columnStaffName] as String? ?? '').isEmpty ? 'OWNER' : row[DatabaseSchema.columnStaffName] as String: row['total'] as int? ?? 0},
    );
  }

  Future<List<ItemProfit>> readItemProfit({required DateTime from, required DateTime to}) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery(ReportsQueries.itemProfit, <Object>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch]);
    final List<ItemProfit> profits = <ItemProfit>[
      for (final Map<String, Object?> row in rows)
        ItemProfit(
          costCents: row['cost'] as int? ?? 0,
          linesWithoutCost: row['missing'] as int? ?? 0,
          qtyMilli: row['qty'] as int? ?? 0,
          revenueCents: row['revenue'] as int? ?? 0,
          name: row['item_name'] as String? ?? '',
          unitName: _baseUnitName(row['units'] as String?) ?? row['line_unit'] as String? ?? '',
        ),
    ];
    return profits..sort((ItemProfit a, ItemProfit b) => a.hasCost == b.hasCost ? b.profitCents.compareTo(a.profitCents) : (a.hasCost ? -1 : 1));
  }

  Future<List<StockHealth>> readStockHealth(DateTime now) async {
    final Database db = await _source.open();
    final int windowStart = DateTime(now.year, now.month, now.day - StockHealth.windowDays).millisecondsSinceEpoch;
    final List<Map<String, Object?>> rows = await db.rawQuery(ReportsQueries.stockHealth, <Object>[windowStart]);
    final List<StockHealth> health = <StockHealth>[];
    for (final Map<String, Object?> row in rows) {
      final int stockMilli = row['stock'] as int? ?? 0;
      final int soldMilli = row['sold'] as int? ?? 0;
      final StockHealthKind? kind = StockHealth.kindOf(soldMilli: soldMilli, stockMilli: stockMilli, isNew: (row[DatabaseSchema.columnCreatedAt] as int? ?? 0) >= windowStart);
      if (kind == null) continue;
      final List<ItemUnit> units = _units(row[DatabaseSchema.columnUnits] as String?);
      health.add(
        StockHealth(
          costCents: units.isEmpty ? 0 : units.first.costCents,
          soldMilli: soldMilli,
          stockMilli: stockMilli,
          itemId: row[DatabaseSchema.columnId] as String,
          name: row[DatabaseSchema.columnName] as String? ?? '',
          unitName: units.isEmpty ? '' : units.first.name,
          lastSoldAt: row['last_sold'] == null ? null : DateTime.fromMillisecondsSinceEpoch(row['last_sold'] as int),
          kind: kind,
        ),
      );
    }
    return health..sort((StockHealth a, StockHealth b) => b.valueCents.compareTo(a.valueCents));
  }

  Future<List<BillRow>> readBills({required DateTime from, required DateTime to}) async {
    final Database db = await _source.open();
    final List<Object> range = <Object>[from.millisecondsSinceEpoch, to.millisecondsSinceEpoch];
    final List<Map<String, Object?>> bills = await db.rawQuery(ReportsQueries.bills, range);
    final List<Map<String, Object?>> payments = await db.rawQuery(ReportsQueries.billPayments, range);
    final Map<String, Map<PaymentMethod, int>> paidBySale = <String, Map<PaymentMethod, int>>{};
    for (final Map<String, Object?> row in payments) {
      final Map<PaymentMethod, int> paid = paidBySale.putIfAbsent(row[DatabaseSchema.columnSaleId] as String? ?? '', () => <PaymentMethod, int>{});
      final PaymentMethod method = PaymentMethod.fromName(row[DatabaseSchema.columnMethod] as String? ?? '');
      paid[method] = (paid[method] ?? 0) + (row['total'] as int? ?? 0);
    }
    return <BillRow>[
      for (final Map<String, Object?> row in bills)
        BillRow(
          totalCents: row[DatabaseSchema.columnTotalCents] as int? ?? 0,
          vatCents: row[DatabaseSchema.columnVatCents] as int? ?? 0,
          customerName: row[DatabaseSchema.columnCustomerName] as String? ?? '',
          number: row[DatabaseSchema.columnNumber] as String? ?? '',
          staffName: (row[DatabaseSchema.columnStaffName] as String? ?? '').isEmpty ? 'OWNER' : row[DatabaseSchema.columnStaffName] as String,
          paidByMethod: paidBySale[row[DatabaseSchema.columnId]] ?? <PaymentMethod, int>{},
          createdAt: DateTime.fromMillisecondsSinceEpoch(row[DatabaseSchema.columnCreatedAt] as int? ?? 0),
          kind: SaleKind.fromName(row[DatabaseSchema.columnKind] as String? ?? ''),
        ),
    ];
  }

  String? _baseUnitName(String? units) {
    final List<ItemUnit> parsed = _units(units);
    return parsed.isEmpty ? null : parsed.first.name;
  }

  List<ItemUnit> _units(String? units) => units == null ? <ItemUnit>[] : (jsonDecode(units) as List<dynamic>).map((dynamic json) => ItemUnit.fromJson(json as Map<String, dynamic>)).toList();
}
