import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../data/repositories/issued_cheques_repository.dart';
import '../../../models/issued_cheque.dart';
import '../controller/issued_cheques_controller.dart';

final Provider<IssuedChequesRepository> issuedChequesRepositoryProvider = Provider<IssuedChequesRepository>((Ref ref) => IssuedChequesRepository(ref.watch(sqfliteSourceProvider)));

final AsyncNotifierProvider<IssuedChequesController, List<IssuedCheque>> issuedChequesControllerProvider = AsyncNotifierProvider<IssuedChequesController, List<IssuedCheque>>(IssuedChequesController.new);
