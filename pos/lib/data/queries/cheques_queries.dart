import '../sources/database_schema.dart';

abstract final class ChequesQueries {
  static const String all = 'SELECT q.*, (SELECT v.${DatabaseSchema.columnStatus} FROM ${DatabaseSchema.tableChequeEvents} v WHERE v.${DatabaseSchema.columnChequeId} = q.${DatabaseSchema.columnId} ORDER BY v.${DatabaseSchema.columnCreatedAt} DESC LIMIT 1) AS ${DatabaseSchema.columnStatus} FROM ${DatabaseSchema.tableCheques} q ORDER BY q.${DatabaseSchema.columnChequeDate}';
}
