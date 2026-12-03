import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/staff_member.dart';
import '../../../models/staff_role.dart';

class OwnerSessionController extends Notifier<StaffMember?> {
  static const int _attemptsPerLock = 5;
  static const int _maxLockDoublings = 4;

  static const Duration _baseLock = Duration(seconds: 30);
  static const Duration _idleLimit = Duration(minutes: 10);

  int _failedAttempts = 0;

  DateTime _lastActivityAt = DateTime.now();

  DateTime? _lockedUntil;

  bool get needsApproval => state?.role == StaffRole.cashier;

  int get lockSecondsLeft {
    final DateTime? until = _lockedUntil;
    if (until == null) return 0;
    final int seconds = until.difference(DateTime.now()).inSeconds;
    return seconds > 0 ? seconds + 1 : 0;
  }

  Future<StaffMember?> signIn(String pin) async {
    if (lockSecondsLeft > 0) return null;
    if (await ref.read(authRepositoryProvider).verifyPin(pin)) return _accept(StaffMember.owner);
    final StaffMember? member = await ref.read(staffRepositoryProvider).signIn(pin);
    if (member == null) {
      _recordFailure();
      return null;
    }
    return _accept(member);
  }

  Future<bool> approve(String pin) async {
    if (lockSecondsLeft > 0) return false;
    if (await ref.read(authRepositoryProvider).verifyPin(pin)) return _approved();
    final StaffMember? member = await ref.read(staffRepositoryProvider).signIn(pin);
    if (member != null && member.role.canReach(StaffRole.manager)) return _approved();
    _recordFailure();
    return false;
  }

  Future<bool> resetWithRecoveryCode({required String code, required String newPin}) async {
    if (lockSecondsLeft > 0) return false;
    final bool isReset = await ref.read(authRepositoryProvider).resetPinWithRecoveryCode(code: code, newPin: newPin);
    if (!isReset) {
      _recordFailure();
      return false;
    }
    _accept(StaffMember.owner);
    return true;
  }

  Future<bool> changePin({required String currentPin, required String newPin}) => ref.read(authRepositoryProvider).changePin(currentPin: currentPin, newPin: newPin);

  void touch() => _lastActivityAt = DateTime.now();

  void lockIfIdle() {
    final StaffMember? member = state;
    if (member == null || !member.role.canReach(StaffRole.manager)) return;
    if (DateTime.now().difference(_lastActivityAt) >= _idleLimit) lock();
  }

  void lock() => state = null;

  StaffMember _accept(StaffMember member) {
    _failedAttempts = 0;
    _lockedUntil = null;
    touch();
    return state = member;
  }

  bool _approved() {
    _failedAttempts = 0;
    _lockedUntil = null;
    return true;
  }

  void _recordFailure() {
    _failedAttempts++;
    if (_failedAttempts % _attemptsPerLock != 0) return;
    final int doublings = min(_failedAttempts ~/ _attemptsPerLock - 1, _maxLockDoublings);
    _lockedUntil = DateTime.now().add(_baseLock * (1 << doublings));
  }

  @override
  StaffMember? build() => null;
}
