class CashUp {
  final int countedCents;
  final int expectedCents;

  final String id;
  final String note;
  final String staffName;

  final DateTime createdAt;

  const CashUp({required this.countedCents, required this.expectedCents, required this.id, required this.note, required this.staffName, required this.createdAt});

  int get differenceCents => countedCents - expectedCents;
}

class StaffCashTotal {
  final int counts;
  final int overCents;
  final int shortCents;

  final String staffName;

  const StaffCashTotal({required this.counts, required this.overCents, required this.shortCents, required this.staffName});

  int get netCents => overCents - shortCents;

  static List<StaffCashTotal> of(List<CashUp> cashUps) {
    final Map<String, List<CashUp>> byStaff = <String, List<CashUp>>{};
    for (final CashUp cashUp in cashUps) {
      byStaff.putIfAbsent(cashUp.staffName, () => <CashUp>[]).add(cashUp);
    }
    return <StaffCashTotal>[
      for (final MapEntry<String, List<CashUp>> entry in byStaff.entries)
        StaffCashTotal(
          counts: entry.value.length,
          overCents: entry.value.fold(0, (int sum, CashUp cashUp) => sum + (cashUp.differenceCents > 0 ? cashUp.differenceCents : 0)),
          shortCents: entry.value.fold(0, (int sum, CashUp cashUp) => sum + (cashUp.differenceCents < 0 ? -cashUp.differenceCents : 0)),
          staffName: entry.key,
        ),
    ]..sort((StaffCashTotal a, StaffCashTotal b) => b.shortCents.compareTo(a.shortCents));
  }
}
