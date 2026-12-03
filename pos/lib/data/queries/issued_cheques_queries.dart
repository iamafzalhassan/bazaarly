import '../sources/database_schema.dart';

abstract final class IssuedChequesQueries {
  static const String all = '$_current ORDER BY c.${DatabaseSchema.columnChequeDate}';
  static const String byId = '$_current WHERE c.${DatabaseSchema.columnId} = ? LIMIT 1';
  static const String _current = 'SELECT c.*, COALESCE((SELECT v.${DatabaseSchema.columnStatus} $_latestEvent), c.${DatabaseSchema.columnStatus}) AS current_status, COALESCE((SELECT v.${DatabaseSchema.columnCreatedAt} $_latestEvent), c.${DatabaseSchema.columnUpdatedAt}) AS current_at FROM ${DatabaseSchema.tableIssuedCheques} c';
  static const String _latestEvent = 'FROM ${DatabaseSchema.tableIssuedChequeEvents} v WHERE v.${DatabaseSchema.columnChequeId} = c.${DatabaseSchema.columnId} ORDER BY v.${DatabaseSchema.columnCreatedAt} DESC, v.rowid DESC LIMIT 1';
}
