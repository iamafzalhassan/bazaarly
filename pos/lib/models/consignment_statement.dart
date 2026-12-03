class ConsignmentStatementLine {
  final int receivedMilli;
  final int remainingMilli;
  final int returnedMilli;
  final int soldCents;
  final int soldMilli;

  final String itemName;
  final String unitName;

  const ConsignmentStatementLine({required this.receivedMilli, required this.remainingMilli, required this.returnedMilli, required this.soldCents, required this.soldMilli, required this.itemName, required this.unitName});
}

class ConsignmentStatement {
  final int balanceCents;
  final int paidCents;

  final List<ConsignmentStatementLine> lines;

  const ConsignmentStatement({required this.balanceCents, required this.paidCents, required this.lines});

  int get soldCents => lines.fold(0, (int sum, ConsignmentStatementLine line) => sum + line.soldCents);
}
