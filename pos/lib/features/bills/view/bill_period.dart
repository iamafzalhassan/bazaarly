enum BillPeriod {
  today,
  week,
  month,
  all;

  String get label => switch (this) {
    BillPeriod.today => 'Today',
    BillPeriod.week => '7 Days',
    BillPeriod.month => '30 Days',
    BillPeriod.all => 'All',
  };

  bool includes(DateTime createdAt, DateTime now) {
    final DateTime today = DateTime(now.year, now.month, now.day);
    return switch (this) {
      BillPeriod.today => !createdAt.isBefore(today),
      BillPeriod.week => !createdAt.isBefore(today.subtract(const Duration(days: 6))),
      BillPeriod.month => !createdAt.isBefore(today.subtract(const Duration(days: 29))),
      BillPeriod.all => true,
    };
  }
}
