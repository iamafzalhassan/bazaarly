import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/held_bill.dart';

class HeldBillsController extends AsyncNotifier<List<HeldBill>> {
  Future<void> save(HeldBill bill) async {
    await ref.read(heldBillsRepositoryProvider).save(bill);
    await _reload();
  }

  Future<void> delete(String id) async {
    await ref.read(heldBillsRepositoryProvider).delete(id);
    await _reload();
  }

  Future<void> _reload() async => state = AsyncData<List<HeldBill>>(await ref.read(heldBillsRepositoryProvider).readAll());

  @override
  Future<List<HeldBill>> build() => ref.read(heldBillsRepositoryProvider).readAll();
}
