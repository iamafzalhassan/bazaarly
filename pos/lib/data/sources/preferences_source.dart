import 'package:shared_preferences/shared_preferences.dart';

class PreferencesSource {
  static const String keyDeviceId = 'device_id';
  static const String keyDeviceRevoked = 'device_revoked';
  static const String keyLastSyncAt = 'last_sync_at';
  static const String keyPrinterAddress = 'printer_address';
  static const String keyPrinterName = 'printer_name';
  static const String keyPrinterPaper = 'printer_paper';
  static const String keyProfile = 'shop_profile';
  static const String keyProfileDirty = 'shop_profile_dirty';
  static const String keyRepairSequence = 'repair_sequence';
  static const String keySequence = 'bill_sequence';
  static const String keySetupComplete = 'setup_complete';
  static const String keyShopPaidUntil = 'shop_paid_until';
  static const String keyShopSuspended = 'shop_suspended';
  static const String keySyncAnonKey = 'sync_anon_key';
  static const String keySyncCursor = 'sync_cursor';
  static const String keySyncCursorId = 'sync_cursor_id';
  static const String keySyncCursorTable = 'sync_cursor_table';
  static const String keySyncUrl = 'sync_url';

  late final SharedPreferences _preferences;

  Future<void> init() async => _preferences = await SharedPreferences.getInstance();

  bool getBool(String key, {bool fallback = false}) => _preferences.getBool(key) ?? fallback;

  int getInt(String key, {int fallback = 0}) => _preferences.getInt(key) ?? fallback;

  String? getString(String key) => _preferences.getString(key);

  Future<void> setBool(String key, bool value) => _preferences.setBool(key, value);

  Future<void> setInt(String key, int value) => _preferences.setInt(key, value);

  Future<void> setString(String key, String value) => _preferences.setString(key, value);

  Future<void> remove(String key) => _preferences.remove(key);
}
