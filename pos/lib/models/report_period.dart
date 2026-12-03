enum ReportPeriod {
  today,
  week,
  month,
  year,
  custom;

  String get label => switch (this) {
    ReportPeriod.today => 'Today',
    ReportPeriod.week => '7 Days',
    ReportPeriod.month => '30 Days',
    ReportPeriod.year => '12 Months',
    ReportPeriod.custom => 'Custom',
  };

  (DateTime, DateTime) range(DateTime now) {
    final DateTime end = DateTime(now.year, now.month, now.day + 1);
    return switch (this) {
      ReportPeriod.today || ReportPeriod.custom => (DateTime(now.year, now.month, now.day), end),
      ReportPeriod.week => (DateTime(now.year, now.month, now.day - 6), end),
      ReportPeriod.month => (DateTime(now.year, now.month, now.day - 29), end),
      ReportPeriod.year => (DateTime(now.year - 1, now.month, now.day + 1), end),
    };
  }
}

class ReportRange {
  final DateTime from;
  final DateTime to;

  const ReportRange({required this.from, required this.to});

  factory ReportRange.days({required DateTime first, required DateTime last}) => ReportRange(from: DateTime(first.year, first.month, first.day), to: DateTime(last.year, last.month, last.day + 1));

  factory ReportRange.of(ReportPeriod period, DateTime now) {
    final (DateTime from, DateTime to) = period.range(now);
    return ReportRange(from: from, to: to);
  }

  DateTime get lastDay => DateTime(to.year, to.month, to.day - 1);

  @override
  bool operator ==(Object other) => other is ReportRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}
