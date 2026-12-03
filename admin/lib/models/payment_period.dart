enum PaymentPeriod {
  month,
  twoMonths,
  year,
  all;

  String get label => switch (this) {
    PaymentPeriod.month => 'This Month',
    PaymentPeriod.twoMonths => '2 Months',
    PaymentPeriod.year => 'This Year',
    PaymentPeriod.all => 'All Time',
  };

  DateTime? from(DateTime now) => switch (this) {
    PaymentPeriod.month => DateTime(now.year, now.month),
    PaymentPeriod.twoMonths => DateTime(now.year, now.month - 1),
    PaymentPeriod.year => DateTime(now.year),
    PaymentPeriod.all => null,
  };
}
