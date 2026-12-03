import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../data/repositories/admin_repository.dart';

class AuthController extends AsyncNotifier<String?> {
  Future<String?> signIn({required String email, required String password}) async {
    try {
      state = AsyncData<String?>(await ref.read(adminRepositoryProvider).signIn(email: email, password: password));
    } catch (error) {
      return problemOf(error);
    }
    return null;
  }

  Future<void> signOut() async {
    await ref.read(adminRepositoryProvider).signOut();
    _signedOut();
  }

  void _signedOut() {
    if (state.valueOrNull == null) return;
    refreshAll(ref.invalidate);
    state = const AsyncData<String?>(null);
  }

  @override
  Future<String?> build() {
    final AdminRepository repository = ref.read(adminRepositoryProvider);
    repository.onSessionLost = _signedOut;
    return repository.restore();
  }
}
