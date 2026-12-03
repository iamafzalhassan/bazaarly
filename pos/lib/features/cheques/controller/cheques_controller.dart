import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/cheque.dart';
import '../../../models/cheque_status.dart';

class ChequesController extends AsyncNotifier<List<Cheque>> {
  Future<void> setStatus(Cheque cheque, ChequeStatus status) async {
    await ref.read(chequesRepositoryProvider).setStatus(cheque, status);
    logActivity(ref, 'CHEQUE ${status.label.toUpperCase()}', '${cheque.bank} ${cheque.number}  ${cheque.customerName}');
    ref.invalidate(customersControllerProvider);
    state = AsyncData<List<Cheque>>(await ref.read(chequesRepositoryProvider).readAll());
  }

  @override
  Future<List<Cheque>> build() => ref.read(chequesRepositoryProvider).readAll();
}
