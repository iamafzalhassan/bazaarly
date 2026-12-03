import 'payment_method.dart';
import 'sale_kind.dart';

class TopItem {
  final int amountCents;
  final int qtyMilli;

  final String description;
  final String unitName;

  const TopItem({required this.amountCents, required this.qtyMilli, required this.description, required this.unitName});
}

class DaySales {
  final int billCount;
  final int returnsCents;
  final int salesCents;

  final DateTime day;

  const DaySales({required this.billCount, required this.returnsCents, required this.salesCents, required this.day});
}

class BillRow {
  final int totalCents;
  final int vatCents;

  final String customerName;
  final String number;
  final String staffName;

  final Map<PaymentMethod, int> paidByMethod;

  final DateTime createdAt;

  final SaleKind kind;

  const BillRow({required this.totalCents, required this.vatCents, required this.customerName, required this.number, required this.staffName, required this.paidByMethod, required this.createdAt, required this.kind});
}

class Report {
  final int badDebtCents;
  final int billCount;
  final int discountCents;
  final int expensesCents;
  final int linesWithoutCost;
  final int owedCents;
  final int profitCents;
  final int returnsCents;
  final int salesCents;
  final int vatCents;
  final int yearSalesCents;

  final List<DaySales> byDay;
  final List<TopItem> topItems;

  final Map<PaymentMethod, int> byMethod;
  final Map<String, int> byStaff;

  const Report({
    this.badDebtCents = 0,
    required this.billCount,
    required this.discountCents,
    required this.expensesCents,
    required this.linesWithoutCost,
    required this.owedCents,
    required this.profitCents,
    required this.returnsCents,
    required this.salesCents,
    required this.vatCents,
    required this.yearSalesCents,
    required this.byDay,
    required this.topItems,
    required this.byMethod,
    required this.byStaff,
  });

  int get averageBillCents => billCount == 0 ? 0 : salesCents ~/ billCount;
  int get netAfterExpensesCents => profitCents - expensesCents - badDebtCents;
  int get netSalesCents => salesCents - returnsCents;
}
