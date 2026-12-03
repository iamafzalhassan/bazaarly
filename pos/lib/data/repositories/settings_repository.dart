import 'dart:convert';

import '../../core/utils/invoice_number_generator.dart';
import '../../models/shop_profile.dart';
import '../sources/preferences_source.dart';

class SettingsRepository {
  final PreferencesSource _preferences;

  SettingsRepository(this._preferences);

  bool get isSetupComplete => _preferences.getBool(PreferencesSource.keySetupComplete);

  int get nextSequence => _preferences.getInt(PreferencesSource.keySequence) + 1;

  String get billNumberPrefix {
    final ShopProfile current = profile;
    return InvoiceNumberGenerator.build(sequence: 0, deviceId: current.deviceId, prefix: current.invoicePrefix).replaceFirst(RegExp(r'0+$'), '');
  }

  String get pendingBillNumber => billNumberAfter(0);

  ShopProfile get profile {
    final String? raw = _preferences.getString(PreferencesSource.keyProfile);
    if (raw == null) return ShopProfile.empty;
    return ShopProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveProfile(ShopProfile profile) async {
    await _preferences.setString(PreferencesSource.keyProfile, jsonEncode(profile.toJson()));
    await _preferences.setBool(PreferencesSource.keyProfileDirty, true);
  }

  Future<void> markSetupComplete() => _preferences.setBool(PreferencesSource.keySetupComplete, true);

  Future<void> startAfterSequence(int usedSequence) => _preferences.setInt(PreferencesSource.keySequence, usedSequence);

  Future<void> skipPastSequence(int usedSequence) async {
    if (usedSequence >= nextSequence) await _preferences.setInt(PreferencesSource.keySequence, usedSequence);
  }

  Future<void> commitPendingBillNumber() => commitBillNumbers(1);

  String billNumberAfter(int skipped) {
    final ShopProfile current = profile;
    return InvoiceNumberGenerator.build(sequence: nextSequence + skipped, deviceId: current.deviceId, prefix: current.invoicePrefix);
  }

  Future<void> commitBillNumbers(int count) => _preferences.setInt(PreferencesSource.keySequence, nextSequence - 1 + count);
}
