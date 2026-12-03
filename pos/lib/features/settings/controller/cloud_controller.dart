import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/utils/background.dart';
import '../../../data/repositories/cloud_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/sources/supabase_source.dart';
import '../../../models/sync_result.dart';
import '../../reports/controller/reports_export_controller.dart';
import 'cloud_state.dart';

class CloudController extends Notifier<CloudState> {
  String get deviceId => _cloud.deviceId;

  CloudRepository get _cloud => ref.read(cloudRepositoryProvider);

  Future<String?> connect({required String anonKey, required String email, required bool isNewAccount, required String password, required String url}) async {
    try {
      await _cloud.connect(anonKey: anonKey, email: email, isNewAccount: isNewAccount, password: password, url: url);
    } on SupabaseException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not reach the server. Check the internet and the project URL.';
    }
    state = state.copyWith(clearError: true, email: email.trim(), isConnected: true);
    return sync();
  }

  Future<void> disconnect() async {
    if (state.isSuspended) return;
    await _cloud.disconnect();
    state = CloudState.initial;
  }

  Future<String?> sync() async {
    if (state.isSyncing || !state.isConnected) return null;
    state = state.copyWith(clearError: true, isSyncing: true);
    try {
      final SyncResult result = await _cloud.sync(deviceName: 'TABLET ${ref.read(settingsControllerProvider).deviceId}  ·  ${ref.read(settingsControllerProvider).name}');
      if (result.pulled > 0) {
        await _skipUsedBillNumbers();
        _refreshAll();
      }
      state = state.copyWith(
        clearPaidUntil: _cloud.paidUntil == null,
        error: result.hasNumberClash ? 'Another tablet uses the same tablet letter. Its clashing bills were copied with an extra code on the number. Give each tablet its own letter in Shop Details.' : null,
        isRevoked: result.isRevoked,
        isSuspended: result.isSuspended,
        isSyncing: false,
        lastSyncAt: _cloud.lastSyncAt,
        paidUntil: _cloud.paidUntil,
      );
      if (!result.isRevoked && !result.isSuspended) unawaited(loadDevices());
      return null;
    } on SupabaseException catch (error) {
      final String message = error.message.contains('row-level security') ? 'The server refused this tablet. Bazaarly may have locked it or paused the shop. Call Bazaarly.' : error.message;
      state = state.copyWith(error: message, isSyncing: false);
      return message;
    } catch (_) {
      const String message = 'Sync failed. It will try again when the internet is back.';
      state = state.copyWith(error: message, isSyncing: false);
      return message;
    }
  }

  Future<void> loadDevices() async {
    try {
      state = state.copyWith(devices: await _cloud.readDevices());
    } catch (_) {
      return;
    }
  }

  Future<String?> setRevoked(CloudDevice device, {required bool isRevoked}) async {
    try {
      await _cloud.setRevoked(device.id, isRevoked: isRevoked);
    } on SupabaseException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not reach the server. Check the internet and try again.';
    }
    logActivity(ref, isRevoked ? 'TABLET LOCKED' : 'TABLET UNLOCKED', device.name);
    await loadDevices();
    return null;
  }

  Future<String?> exportData() async {
    final Map<String, Object?> backup = <String, Object?>{'exportedAt': DateTime.now().toIso8601String(), 'shop': ref.read(settingsControllerProvider).toJson(), 'tables': await _cloud.exportAll()};
    final String json = await runInBackground(() => jsonEncode(backup));
    final String stamp = DateTime.now().toIso8601String().substring(0, 10);
    return ref.read(fileExportSourceProvider).saveJson(fileName: 'bazaarly-backup-$stamp.json', json: json);
  }

  Future<void> _skipUsedBillNumbers() async {
    final SettingsRepository settings = ref.read(settingsRepositoryProvider);
    await settings.skipPastSequence(await _cloud.highestSequence(settings.billNumberPrefix));
  }

  void _refreshAll() {
    refreshLedgers(ref);
    ref.invalidate(rangeActivityProvider);
    ref.invalidate(rangeReportProvider);
    ref.invalidate(heldBillsControllerProvider);
    ref.invalidate(repairsControllerProvider);
    ref.invalidate(settingsControllerProvider);
    ref.invalidate(staffControllerProvider);
    ref.invalidate(suppliersControllerProvider);
  }

  @override
  CloudState build() {
    final CloudRepository cloud = ref.read(cloudRepositoryProvider);
    unawaited(_restore(cloud));
    return CloudState.initial.copyWith(isRevoked: cloud.isRevoked, lastSyncAt: cloud.lastSyncAt);
  }

  Future<void> _restore(CloudRepository cloud) async {
    final String? email = await cloud.signedInEmail();
    if (email == null || !cloud.isConfigured) return;
    state = state.copyWith(email: email, isConnected: true, isSuspended: cloud.isSuspended, paidUntil: cloud.paidUntil);
    unawaited(sync());
  }
}
