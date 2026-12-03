import '../../../models/day_close.dart';
import '../../../models/day_summary.dart';
import '../../../models/expense.dart';

class TodayState {
  final int lateBills;

  final List<Expense> expenses;

  final DayClose? close;

  final DaySummary summary;
  final DaySummary? unclosedYesterday;

  const TodayState({this.lateBills = 0, required this.expenses, this.close, required this.summary, this.unclosedYesterday});

  bool get isClosed => close?.isClosed ?? false;
}
