import 'dart:math';

import 'ledger_entry.dart';

class Aging {
  static const List<int> bucketDays = <int>[30, 60, 90];
  static const List<String> labels = <String>['0-30 DAYS', '31-60 DAYS', '61-90 DAYS', 'OVER 90 DAYS'];

  final List<int> bucketsCents;

  final DateTime? oldestOpenAt;

  const Aging(this.bucketsCents, {this.oldestOpenAt});

  factory Aging.from(List<LedgerEntry> entries, DateTime now) {
    final List<LedgerEntry> debits = entries.where((LedgerEntry entry) => entry.amountCents > 0).toList()..sort((LedgerEntry a, LedgerEntry b) => a.agingDate.compareTo(b.agingDate));
    int credits = entries.where((LedgerEntry entry) => entry.amountCents < 0).fold(0, (int sum, LedgerEntry entry) => sum - entry.amountCents);
    final List<int> buckets = List<int>.filled(labels.length, 0);
    DateTime? oldestOpenAt;
    for (final LedgerEntry debit in debits) {
      final int settled = min(credits, debit.amountCents);
      credits -= settled;
      final int open = debit.amountCents - settled;
      if (open <= 0) continue;
      oldestOpenAt ??= debit.agingDate;
      final int days = now.difference(debit.agingDate).inDays;
      final int bucket = bucketDays.indexWhere((int limit) => days <= limit);
      buckets[bucket < 0 ? labels.length - 1 : bucket] += open;
    }
    return Aging(buckets, oldestOpenAt: oldestOpenAt);
  }

  bool get hasOverdue => bucketsCents.skip(1).any((int cents) => cents > 0);

  int get overdueCents => bucketsCents.skip(1).fold(0, (int sum, int cents) => sum + cents);
}
