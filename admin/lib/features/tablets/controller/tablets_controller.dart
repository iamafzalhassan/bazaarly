import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/tablet.dart';

class TabletsController extends AsyncNotifier<List<Tablet>> {
  Future<String?> setLocked(Tablet tablet, {required bool isLocked}) async {
    try {
      await ref.read(adminRepositoryProvider).setTabletLock(tablet, isLocked: isLocked);
    } catch (error) {
      return problemOf(error);
    }
    ref.invalidate(shopsControllerProvider);
    await reload();
    return null;
  }

  Future<void> reload() async => state = await AsyncValue.guard(ref.read(adminRepositoryProvider).readTablets);

  @override
  Future<List<Tablet>> build() => ref.read(adminRepositoryProvider).readTablets();
}
