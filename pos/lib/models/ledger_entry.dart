import 'ledger_kind.dart';

class LedgerEntry {
  final int amountCents;

  final String id;
  final String note;

  final DateTime createdAt;
  final DateTime? agedFrom;

  final LedgerKind kind;

  const LedgerEntry({required this.amountCents, required this.id, required this.note, required this.createdAt, this.agedFrom, required this.kind});

  bool get isDebit => amountCents > 0;

  DateTime get agingDate => agedFrom ?? createdAt;
}
