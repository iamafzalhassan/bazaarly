import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/shop_profile.dart';
import '../../../models/trade_pack.dart';

class SettingsController extends Notifier<ShopProfile> {
  Future<void> save(ShopProfile profile) async {
    await ref.read(settingsRepositoryProvider).saveProfile(profile);
    state = profile;
  }

  Future<void> saveDetails(ShopProfile details) => save(state.withDetails(details));

  Future<void> toggleTradePack(TradePack pack) {
    final List<TradePack> packs = state.hasPack(pack) ? state.tradePacks.where((TradePack current) => current != pack).toList() : <TradePack>[...state.tradePacks, pack];
    return save(state.copyWith(tradePacks: TradePack.values.where(packs.contains).toList()));
  }

  @override
  ShopProfile build() => ref.read(settingsRepositoryProvider).profile;
}
