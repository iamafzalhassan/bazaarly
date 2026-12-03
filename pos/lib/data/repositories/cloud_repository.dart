import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/shop_profile.dart';
import '../../models/sync_result.dart';
import '../sources/database_schema.dart';
import '../sources/preferences_source.dart';
import '../sources/secure_storage_source.dart';
import '../sources/sqflite_source.dart';
import '../sources/supabase_source.dart';
import '../sources/sync_schema.dart';
import 'ledger_writes.dart';

class CloudRepository {
  static const int batchSize = 500;
  static const int clashSuffixLength = 6;

  static const String profileRowId = 'shop_profile';
  static const String settingsTable = 'settings';

  final PreferencesSource _preferences;

  final SecureStorageSource _secure;

  final SqfliteSource _source;

  final SupabaseSource _supabase;

  bool _hasNumberClash = false;

  Future<void> _lock = Future<void>.value();

  Future<SupabaseSession>? _refreshing;

  Future<SyncResult>? _syncing;

  CloudRepository(this._preferences, this._secure, this._source, this._supabase);

  bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
  bool get isRevoked => _preferences.getBool(PreferencesSource.keyDeviceRevoked);
  bool get isSuspended => _preferences.getBool(PreferencesSource.keyShopSuspended);

  String get anonKey => _preferences.getString(PreferencesSource.keySyncAnonKey) ?? '';
  String get deviceId {
    final String? stored = _preferences.getString(PreferencesSource.keyDeviceId);
    if (stored != null) return stored;
    final String created = LedgerWrites.newId();
    _preferences.setString(PreferencesSource.keyDeviceId, created).ignore();
    return created;
  }

  String get url => _preferences.getString(PreferencesSource.keySyncUrl) ?? '';

  DateTime? get lastSyncAt {
    final int millis = _preferences.getInt(PreferencesSource.keyLastSyncAt);
    return millis == 0 ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  DateTime? get paidUntil => DateTime.tryParse(_preferences.getString(PreferencesSource.keyShopPaidUntil) ?? '');

  Future<String?> signedInEmail() async => (await _session())?.email;

  Future<void> connect({required String anonKey, required String email, required bool isNewAccount, required String password, required String url}) async {
    final String cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final SupabaseSession session = isNewAccount
        ? await _supabase.signUp(anonKey: anonKey.trim(), email: email.trim(), password: password, url: cleanUrl)
        : await _supabase.signIn(anonKey: anonKey.trim(), email: email.trim(), password: password, url: cleanUrl);
    await _preferences.setString(PreferencesSource.keySyncUrl, cleanUrl);
    await _preferences.setString(PreferencesSource.keySyncAnonKey, anonKey.trim());
    await _secure.write(SecureStorageSource.keySupabaseSession, jsonEncode(session.toJson()));
  }

  Future<void> disconnect() async {
    await _secure.delete(SecureStorageSource.keySupabaseSession);
    await _preferences.remove(PreferencesSource.keySyncCursor);
    await _preferences.remove(PreferencesSource.keySyncCursorId);
    await _preferences.remove(PreferencesSource.keySyncCursorTable);
    await _preferences.remove(PreferencesSource.keyShopPaidUntil);
    await _preferences.remove(PreferencesSource.keyShopSuspended);
    await _preferences.remove(PreferencesSource.keyDeviceRevoked);
  }

  Future<SyncResult> sync({required String deviceName}) => _syncing ??= _locked(() => _sync(deviceName)).whenComplete(() => _syncing = null);

  Future<List<CloudDevice>> readDevices() async {
    final SupabaseSession session = await _freshSession();
    final List<Map<String, dynamic>> rows = await _supabase.select(anonKey: anonKey, path: 'devices?select=id,name,revoked,last_seen&order=last_seen.desc', session: session, url: url);
    return rows
        .map(
          (Map<String, dynamic> row) =>
              CloudDevice(isRevoked: row['revoked'] == true, id: row['id'] as String? ?? '', name: row['name'] as String? ?? '', lastSeen: DateTime.tryParse(row['last_seen'] as String? ?? '')?.toLocal() ?? DateTime.now()),
        )
        .toList();
  }

  Future<void> setRevoked(String id, {required bool isRevoked}) async {
    final SupabaseSession session = await _freshSession();
    await _supabase.update(anonKey: anonKey, filter: 'id=eq.$id', session: session, table: 'devices', url: url, values: <String, dynamic>{'revoked': isRevoked});
  }

  Future<Map<String, List<Map<String, Object?>>>> exportAll() async {
    final Database db = await _source.open();
    return <String, List<Map<String, Object?>>>{for (final String table in SyncSchema.allSyncedTables) table: await db.query(table)};
  }

  Future<void> restoreAll(Map<String, List<Map<String, dynamic>>> tables) => _locked(() => _restoreAll(tables));

  Future<Set<String>> usedDeviceLetters() async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.rawQuery("SELECT DISTINCT RTRIM(${DatabaseSchema.columnNumber}, '0123456789') AS head FROM ${DatabaseSchema.tableSales}");
    final RegExp billHead = RegExp(r'-([A-Z])-$');
    final Set<String> letters = <String>{
      for (final Map<String, Object?> row in rows)
        if (billHead.firstMatch(row['head'] as String? ?? '') case final RegExpMatch match) match.group(1)!,
    };
    if (!isConfigured || await _session() == null) return letters;
    try {
      for (final CloudDevice device in await readDevices()) {
        if (device.id == deviceId) continue;
        final RegExpMatch? match = RegExp(r'^TABLET ([A-Z])\b').firstMatch(device.name);
        if (match != null) letters.add(match.group(1)!);
      }
    } catch (_) {
      return letters;
    }
    return letters;
  }

  Future<int> highestSequence(String numberPrefix) async {
    final Database db = await _source.open();
    final List<Map<String, Object?>> rows = await db.query(DatabaseSchema.tableSales, columns: <String>[DatabaseSchema.columnNumber], where: '${DatabaseSchema.columnNumber} LIKE ?', whereArgs: <Object>['$numberPrefix%']);
    int highest = 0;
    for (final Map<String, Object?> row in rows) {
      final String number = row[DatabaseSchema.columnNumber] as String? ?? '';
      if (!number.startsWith(numberPrefix)) continue;
      final int? sequence = int.tryParse(number.substring(numberPrefix.length));
      if (sequence != null && sequence > highest) highest = sequence;
    }
    return highest;
  }

  Future<T> _locked<T>(Future<T> Function() action) {
    final Future<T> result = _lock.then((_) => action());
    _lock = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _restoreAll(Map<String, List<Map<String, dynamic>>> tables) async {
    final Database db = await _source.open();
    await db.execute('PRAGMA foreign_keys = OFF');
    try {
      await db.transaction((Transaction txn) async {
        final int lastQueued = Sqflite.firstIntValue(await txn.rawQuery('SELECT COALESCE(MAX(${SyncSchema.columnSeq}), 0) FROM ${SyncSchema.tableOutbox}')) ?? 0;
        for (final String table in SyncSchema.allSyncedTables) {
          final Set<String> known = (await txn.rawQuery('PRAGMA table_info($table)')).map((Map<String, Object?> row) => row['name'] as String).toSet();
          await txn.delete(table);
          final List<Map<String, dynamic>> rows = tables[table] ?? const <Map<String, dynamic>>[];
          for (int start = 0; start < rows.length; start += batchSize) {
            final Batch batch = txn.batch();
            for (final Map<String, dynamic> row in rows.skip(start).take(batchSize)) {
              batch.insert(table, <String, Object?>{
                for (final MapEntry<String, dynamic> entry in row.entries)
                  if (known.contains(entry.key)) entry.key: _sqlValue(entry.value),
              }, conflictAlgorithm: ConflictAlgorithm.replace);
            }
            await batch.commit(noResult: true);
          }
        }
        await txn.delete(SyncSchema.tableOutbox, where: '${SyncSchema.columnSeq} > ? AND ${SyncSchema.columnOp} = ?', whereArgs: <Object>[lastQueued, SyncSchema.opDelete]);
      });
    } finally {
      await db.execute('PRAGMA foreign_keys = ON');
    }
    await _preferences.remove(PreferencesSource.keySyncCursor);
    await _preferences.remove(PreferencesSource.keySyncCursorId);
    await _preferences.remove(PreferencesSource.keySyncCursorTable);
  }

  Future<SupabaseSession?> _session() async {
    final String? raw = await _secure.read(SecureStorageSource.keySupabaseSession);
    return raw == null ? null : SupabaseSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<SyncResult> _sync(String deviceName) async {
    final SupabaseSession session = await _freshSession();
    if (await _readAccount(session)) return const SyncResult(isRevoked: false, isSuspended: true, pulled: 0, pushed: 0);
    await _supabase.upsert(
      anonKey: anonKey,
      conflict: 'shop_id,id',
      rows: <Map<String, dynamic>>[
        <String, dynamic>{'id': deviceId, 'last_seen': DateTime.now().toUtc().toIso8601String(), 'name': deviceName},
      ],
      session: session,
      table: 'devices',
      url: url,
    );
    final List<Map<String, dynamic>> devices = await _supabase.select(anonKey: anonKey, path: 'devices?select=*&id=eq.$deviceId', session: session, url: url);
    final bool isRevoked = devices.isNotEmpty && (devices.first['revoked'] == true || devices.first['admin_locked'] == true);
    await _preferences.setBool(PreferencesSource.keyDeviceRevoked, isRevoked);
    if (isRevoked) return const SyncResult(isRevoked: true, pulled: 0, pushed: 0);
    final int pushed = await _push(session);
    final int pulled = await _pull(session);
    await _preferences.setInt(PreferencesSource.keyLastSyncAt, DateTime.now().millisecondsSinceEpoch);
    final bool hasNumberClash = _hasNumberClash;
    _hasNumberClash = false;
    return SyncResult(hasNumberClash: hasNumberClash, isRevoked: false, pulled: pulled, pushed: pushed);
  }

  Future<bool> _readAccount(SupabaseSession session) async {
    final List<Map<String, dynamic>> rows;
    try {
      rows = await _supabase.select(anonKey: anonKey, path: 'shop_accounts?select=status,paid_until,monthly_fee_cents', session: session, url: url);
    } on SupabaseException catch (error) {
      if (error.statusCode == 400 || error.statusCode == 401 || error.statusCode == 403 || error.statusCode == 404) return isSuspended;
      rethrow;
    }
    final Map<String, dynamic>? account = rows.firstOrNull;
    final bool suspended = account?['status'] == 'suspended';
    final String? paidUntil = account?['paid_until'] as String?;
    await _preferences.setBool(PreferencesSource.keyShopSuspended, suspended);
    paidUntil == null || ((account?['monthly_fee_cents'] as num?) ?? 0) <= 0 ? await _preferences.remove(PreferencesSource.keyShopPaidUntil) : await _preferences.setString(PreferencesSource.keyShopPaidUntil, paidUntil);
    return suspended;
  }

  Future<SupabaseSession> _freshSession() async {
    final SupabaseSession? stored = await _session();
    if (stored == null || !isConfigured) throw const SupabaseException(401, 'Sign in to cloud backup first.');
    if (!stored.isExpiring) return stored;
    return _refreshing ??= _refresh(stored).whenComplete(() => _refreshing = null);
  }

  Future<SupabaseSession> _refresh(SupabaseSession stored) async {
    final SupabaseSession refreshed = await _supabase.refresh(anonKey: anonKey, session: stored, url: url);
    await _secure.write(SecureStorageSource.keySupabaseSession, jsonEncode(refreshed.toJson()));
    return refreshed;
  }

  Future<int> _push(SupabaseSession session) async {
    final Database db = await _source.open();
    int pushed = 0;
    if (_preferences.getBool(PreferencesSource.keyProfileDirty)) {
      final String? raw = _preferences.getString(PreferencesSource.keyProfile);
      final Map<String, dynamic> profile = Map<String, dynamic>.of(jsonDecode(raw ?? '{}') as Map<String, dynamic>)..remove('deviceId');
      await _supabase.upsert(anonKey: anonKey, conflict: 'shop_id,table_name,id', rows: <Map<String, dynamic>>[_record(settingsTable, profileRowId, profile, false)], session: session, table: 'records', url: url);
      if (_preferences.getString(PreferencesSource.keyProfile) == raw) await _preferences.setBool(PreferencesSource.keyProfileDirty, false);
    }
    while (true) {
      final List<Map<String, Object?>> queued = await db.query(SyncSchema.tableOutbox, limit: batchSize, orderBy: SyncSchema.columnSeq);
      if (queued.isEmpty) return pushed;
      final Map<String, Map<String, Map<String, Object?>>> rowsByTable = await _readQueuedRows(db, queued);
      final List<Map<String, dynamic>> records = <Map<String, dynamic>>[
        for (final Map<String, Object?> entry in queued)
          if (rowsByTable[entry[SyncSchema.columnTableName]]?[entry[SyncSchema.columnRowId]] case final Map<String, Object?> row)
            _record(entry[SyncSchema.columnTableName] as String, entry[SyncSchema.columnRowId] as String, Map<String, dynamic>.of(row), false)
          else
            _record(entry[SyncSchema.columnTableName] as String, entry[SyncSchema.columnRowId] as String, <String, dynamic>{}, true),
      ];
      await _supabase.upsert(anonKey: anonKey, conflict: 'shop_id,table_name,id', rows: records, session: session, table: 'records', url: url);
      final Batch batch = db.batch();
      for (final Map<String, Object?> entry in queued) {
        batch.delete(SyncSchema.tableOutbox, where: '${SyncSchema.columnSeq} = ?', whereArgs: <Object?>[entry[SyncSchema.columnSeq]]);
      }
      await batch.commit(noResult: true);
      pushed += queued.length;
    }
  }

  Future<Map<String, Map<String, Map<String, Object?>>>> _readQueuedRows(Database db, List<Map<String, Object?>> queued) async {
    final Map<String, List<String>> idsByTable = <String, List<String>>{};
    for (final Map<String, Object?> entry in queued) {
      if (entry[SyncSchema.columnOp] == SyncSchema.opDelete) continue;
      idsByTable.putIfAbsent(entry[SyncSchema.columnTableName] as String, () => <String>[]).add(entry[SyncSchema.columnRowId] as String);
    }
    return <String, Map<String, Map<String, Object?>>>{
      for (final MapEntry<String, List<String>> group in idsByTable.entries)
        group.key: <String, Map<String, Object?>>{
          for (final Map<String, Object?> row in await db.query(group.key, where: '${DatabaseSchema.columnId} IN (${List<String>.filled(group.value.length, '?').join(', ')})', whereArgs: group.value))
            row[DatabaseSchema.columnId] as String: row,
        },
    };
  }

  Future<int> _pull(SupabaseSession session) async {
    final Database db = await _source.open();
    final Map<String, Set<String>> columns = <String, Set<String>>{
      for (final String table in SyncSchema.allSyncedTables) table: (await db.rawQuery('PRAGMA table_info($table)')).map((Map<String, Object?> row) => row['name'] as String).toSet(),
    };
    int pulled = 0;
    while (true) {
      final List<Map<String, dynamic>> rows = await _supabase.select(
        anonKey: anonKey,
        path: 'records?select=table_name,id,payload,deleted,updated_at&device_id=neq.$deviceId${_cursorFilter()}&order=updated_at.asc,table_name.asc,id.asc&limit=$batchSize',
        session: session,
        url: url,
      );
      if (rows.isEmpty) return pulled;
      await db.execute('PRAGMA foreign_keys = OFF');
      try {
        await db.transaction((Transaction txn) async {
          await txn.update(SyncSchema.tableState, <String, Object?>{'is_applying': 1});
          for (final Map<String, dynamic> row in rows) {
            await _apply(txn, row, columns);
          }
          await txn.update(SyncSchema.tableState, <String, Object?>{'is_applying': 0});
        });
      } finally {
        await db.execute('PRAGMA foreign_keys = ON');
      }
      final Map<String, dynamic> last = rows.last;
      await _preferences.setString(PreferencesSource.keySyncCursor, last['updated_at'] as String);
      await _preferences.setString(PreferencesSource.keySyncCursorTable, last['table_name'] as String? ?? '');
      await _preferences.setString(PreferencesSource.keySyncCursorId, last['id'] as String? ?? '');
      pulled += rows.length;
      if (rows.length < batchSize) return pulled;
    }
  }

  String _cursorFilter() {
    final String? at = _preferences.getString(PreferencesSource.keySyncCursor);
    if (at == null) return '';
    final String table = _preferences.getString(PreferencesSource.keySyncCursorTable) ?? '';
    if (table.isEmpty) return '&updated_at=gte.${Uri.encodeQueryComponent(at)}';
    final String time = _quoted(at);
    final String name = _quoted(table);
    final String id = _quoted(_preferences.getString(PreferencesSource.keySyncCursorId) ?? '');
    return '&or=${Uri.encodeQueryComponent('(updated_at.gt.$time,and(updated_at.eq.$time,table_name.gt.$name),and(updated_at.eq.$time,table_name.eq.$name,id.gt.$id))')}';
  }

  String _quoted(String value) => '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  Future<void> _apply(Transaction txn, Map<String, dynamic> row, Map<String, Set<String>> columns) async {
    final String table = row['table_name'] as String? ?? '';
    final String id = row['id'] as String? ?? '';
    final Map<String, dynamic> payload = (row['payload'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    if (table == settingsTable && id == profileRowId) {
      final ShopProfile current = ShopProfile.fromJson(jsonDecode(_preferences.getString(PreferencesSource.keyProfile) ?? '{}') as Map<String, dynamic>);
      await _preferences.setString(PreferencesSource.keyProfile, jsonEncode(<String, dynamic>{...payload, 'deviceId': current.deviceId}));
      return;
    }
    final Set<String>? known = columns[table];
    if (known == null) return;
    if (row['deleted'] == true) {
      await txn.delete(table, where: '${DatabaseSchema.columnId} = ?', whereArgs: <Object>[id]);
      return;
    }
    if (table == DatabaseSchema.tableSales) {
      final List<Map<String, Object?>> clash = await txn.query(
        DatabaseSchema.tableSales,
        columns: <String>[DatabaseSchema.columnId],
        limit: 1,
        where: '${DatabaseSchema.columnNumber} = ? AND ${DatabaseSchema.columnId} != ?',
        whereArgs: <Object>[payload[DatabaseSchema.columnNumber] as String? ?? '', id],
      );
      if (clash.isNotEmpty) {
        _hasNumberClash = true;
        await txn.insert(table, <String, Object?>{
          for (final MapEntry<String, dynamic> entry in payload.entries)
            if (known.contains(entry.key)) entry.key: _sqlValue(entry.value),
          DatabaseSchema.columnNumber: '${payload[DatabaseSchema.columnNumber]}-${id.length > clashSuffixLength ? id.substring(0, clashSuffixLength) : id}'.toUpperCase(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        return;
      }
    }
    await txn.insert(table, <String, Object?>{
      for (final MapEntry<String, dynamic> entry in payload.entries)
        if (known.contains(entry.key)) entry.key: _sqlValue(entry.value),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Object? _sqlValue(Object? value) => switch (value) {
    final bool flag => flag ? 1 : 0,
    final double number when number.isFinite && number == number.truncateToDouble() => number.toInt(),
    final Map<String, dynamic> map => jsonEncode(map),
    final List<dynamic> list => jsonEncode(list),
    _ => value,
  };

  Map<String, dynamic> _record(String table, String id, Map<String, dynamic> payload, bool isDeleted) => <String, dynamic>{'deleted': isDeleted, 'device_id': deviceId, 'id': id, 'payload': payload, 'table_name': table};
}
