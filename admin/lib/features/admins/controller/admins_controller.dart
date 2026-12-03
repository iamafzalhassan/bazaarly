import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/admin_account.dart';

class AdminsController extends AsyncNotifier<List<AdminAccount>> {
  Future<String?> add(String email) async {
    try {
      await ref.read(adminRepositoryProvider).addAdmin(email);
    } catch (error) {
      return problemOf(error);
    }
    await reload();
    return null;
  }

  Future<String?> remove(AdminAccount admin) async {
    try {
      await ref.read(adminRepositoryProvider).removeAdmin(admin.userId);
    } catch (error) {
      return problemOf(error);
    }
    await reload();
    return null;
  }

  Future<void> reload() async => state = await AsyncValue.guard(ref.read(adminRepositoryProvider).readAdmins);

  @override
  Future<List<AdminAccount>> build() => ref.read(adminRepositoryProvider).readAdmins();
}
