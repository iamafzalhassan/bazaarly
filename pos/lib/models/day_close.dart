import 'day_close_kind.dart';
import 'day_summary.dart';

class DayClose {
  final String id;
  final String number;
  final String staffName;

  final DateTime createdAt;
  final DateTime day;

  final DayCloseKind kind;

  final DaySummary summary;

  const DayClose({required this.id, required this.number, required this.staffName, required this.createdAt, required this.day, required this.kind, required this.summary});

  bool get isClosed => kind == DayCloseKind.close;
}
