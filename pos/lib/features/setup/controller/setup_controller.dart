import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../models/shop_profile.dart';

class SetupController extends Notifier<ShopProfile> {
  static const String _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  bool get hasDownloadedShop => ref.read(cloudControllerProvider).isConnected && downloadedProfile.name.trim().isNotEmpty;

  ShopProfile get downloadedProfile => ref.read(settingsRepositoryProvider).profile;

  void update(ShopProfile profile) => state = profile;

  Future<String> finish(String pin) async {
    final String recoveryCode = await ref.read(authRepositoryProvider).setPin(pin);
    await ref.read(settingsControllerProvider.notifier).save(state);
    return recoveryCode;
  }

  Future<String> finishJoined({required String deviceLetter, required String pin}) async {
    final SettingsRepository settings = ref.read(settingsRepositoryProvider);
    final String recoveryCode = await ref.read(authRepositoryProvider).setPin(pin);
    await ref.read(settingsControllerProvider.notifier).save(settings.profile.copyWith(deviceId: deviceLetter));
    await settings.startAfterSequence(await ref.read(cloudRepositoryProvider).highestSequence(settings.billNumberPrefix));
    unawaited(ref.read(cloudControllerProvider.notifier).sync());
    return recoveryCode;
  }

  String firstFreeLetter(Set<String> used) => _letters.split('').firstWhere((String letter) => !used.contains(letter), orElse: () => 'A');

  Future<void> markComplete() => ref.read(settingsRepositoryProvider).markSetupComplete();

  Future<String?> signIn({required String anonKey, required String email, required String password, required String url}) async {
    final String? problem = await ref.read(cloudControllerProvider.notifier).connect(anonKey: anonKey, email: email, isNewAccount: false, password: password, url: url);
    if (problem != null) return problem;
    return ref.read(cloudControllerProvider).isSuspended ? 'Bazaarly has paused this shop account. Call Bazaarly to switch it back on, then sign in again.' : null;
  }

  Future<Set<String>> usedLetters() => ref.read(cloudRepositoryProvider).usedDeviceLetters();

  @override
  ShopProfile build() => ShopProfile.empty;
}
