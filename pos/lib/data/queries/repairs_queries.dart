import '../sources/database_schema.dart';

abstract final class RepairsQueries {
  static const String highestSequence = 'SELECT MAX(CAST(SUBSTR(${DatabaseSchema.columnNumber}, ?) AS INTEGER)) AS top FROM ${DatabaseSchema.tableRepairs} WHERE ${DatabaseSchema.columnNumber} LIKE ?';
}
