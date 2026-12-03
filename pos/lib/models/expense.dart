class Expense {
  static const List<String> categories = <String>['TEA AND FOOD', 'PORTER', 'TRANSPORT', 'PACKING', 'STATIONERY', 'BROKER COMMISSION', 'RENT AND BILLS', 'SALARY', 'OTHER'];

  final int amountCents;

  final String category;
  final String id;
  final String note;

  final DateTime createdAt;

  const Expense({required this.amountCents, required this.category, required this.id, required this.note, required this.createdAt});
}
