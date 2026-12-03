import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/issued_cheque.dart';
import '../../../models/issued_cheque_status.dart';
import '../providers/issued_cheques_providers.dart';

class IssuedChequesController extends AsyncNotifier<List<IssuedCheque>> {
  Future<void> setStatus(IssuedCheque cheque, IssuedChequeStatus status) async {
    await ref.read(issuedChequesRepositoryProvider).setStatus(cheque, status);
    logActivity(ref, 'ISSUED CHEQUE ${status.label.toUpperCase()}', '${cheque.bank} ${cheque.number}  ${cheque.supplierName}');
    ref.invalidate(suppliersControllerProvider);
    ref.invalidate(supplierLedgerProvider(cheque.supplierId));
    state = AsyncData<List<IssuedCheque>>(await ref.read(issuedChequesRepositoryProvider).readAll());
  }

  @override
  Future<List<IssuedCheque>> build() => ref.read(issuedChequesRepositoryProvider).readAll();
}
