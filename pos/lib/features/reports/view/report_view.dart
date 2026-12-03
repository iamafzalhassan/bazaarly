enum ReportView {
  summary,
  itemProfit,
  stockHealth;

  bool get usesPeriod => this != ReportView.stockHealth;

  String get label => switch (this) {
    ReportView.summary => 'Summary',
    ReportView.itemProfit => 'Profit by Item',
    ReportView.stockHealth => 'Slow and Dead Stock',
  };
}
