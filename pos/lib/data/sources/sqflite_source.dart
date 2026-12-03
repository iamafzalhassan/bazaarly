import 'package:sqflite/sqflite.dart';

import 'database_factory.dart';
import 'database_schema.dart';

class SqfliteSource {
  static const String databaseName = 'bazaarly.db';

  Future<Database>? _opening;

  Future<Database> open() => _opening ??= appDatabaseFactory.openDatabase(
    databaseName,
    options: OpenDatabaseOptions(onConfigure: _configure, onCreate: _create, onUpgrade: _upgrade, version: DatabaseSchema.version),
  );

  Future<void> close() async {
    final Future<Database>? opening = _opening;
    if (opening == null) return;
    _opening = null;
    await (await opening).close();
  }

  static Future<void> _configure(Database db) => db.execute('PRAGMA foreign_keys = ON');

  static Future<void> _create(Database db, int version) => _upgrade(db, 0, version);

  static Future<void> _upgrade(Database db, int from, int to) async {
    final Batch batch = db.batch();
    for (int version = from + 1; version <= to; version++) {
      for (final String statement in DatabaseSchema.migrations[version] ?? <String>[]) {
        batch.execute(statement);
      }
    }
    await batch.commit(noResult: true);
  }
}
