import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/staff_member.dart';

class StaffController extends AsyncNotifier<List<StaffMember>> {
  String newId() => ref.read(staffRepositoryProvider).newId();

  Future<String?> save(StaffMember member, {String? pin}) async {
    if (pin != null) {
      if (await ref.read(authRepositoryProvider).verifyPin(pin)) return 'That PIN belongs to the owner. Pick another.';
      if (await ref.read(staffRepositoryProvider).isPinTaken(pin, exceptId: member.id)) return 'Someone else already uses that PIN. Pick another.';
    }
    await ref.read(staffRepositoryProvider).save(member, pin: pin);
    state = AsyncData<List<StaffMember>>(await ref.read(staffRepositoryProvider).readAll());
    return null;
  }

  @override
  Future<List<StaffMember>> build() => ref.read(staffRepositoryProvider).readAll();
}
