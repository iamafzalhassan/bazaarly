import 'item.dart';

class ItemImportError {
  final int line;

  final String message;

  const ItemImportError({required this.line, required this.message});
}

class ItemImportRow {
  final bool isNew;

  final int line;
  final int stockChangeMilli;

  final Item item;

  const ItemImportRow({required this.isNew, required this.line, required this.stockChangeMilli, required this.item});
}

class ItemImportPlan {
  final List<ItemImportError> errors;
  final List<ItemImportRow> rows;

  const ItemImportPlan({required this.errors, required this.rows});

  bool get isEmpty => rows.isEmpty;

  int get newCount => rows.where((ItemImportRow row) => row.isNew).length;
  int get updatedCount => rows.length - newCount;
}
