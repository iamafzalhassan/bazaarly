import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/admin_repository.dart';
import '../data/sources/download_source.dart';
import '../data/sources/session_store.dart';
import '../data/sources/supabase_source.dart';
import '../features/admins/controller/admins_controller.dart';
import '../features/auth/controller/auth_controller.dart';
import '../features/payments/controller/payments_controller.dart';
import '../features/shops/controller/shops_controller.dart';
import '../features/tablets/controller/tablets_controller.dart';
import '../models/admin_account.dart';
import '../models/day_sales.dart';
import '../models/payment_period.dart';
import '../models/shop.dart';
import '../models/shop_payment.dart';
import '../models/tablet.dart';

final Provider<DownloadSource> downloadSourceProvider = Provider<DownloadSource>((Ref ref) => DownloadSource());

final Provider<SessionStore> sessionStoreProvider = Provider<SessionStore>((Ref ref) => SessionStore());

final Provider<SupabaseSource> supabaseSourceProvider = Provider<SupabaseSource>((Ref ref) {
  final SupabaseSource source = SupabaseSource();
  ref.onDispose(source.close);
  return source;
});

final Provider<AdminRepository> adminRepositoryProvider = Provider<AdminRepository>((Ref ref) => AdminRepository(ref.watch(sessionStoreProvider), ref.watch(supabaseSourceProvider)));

final AsyncNotifierProvider<AdminsController, List<AdminAccount>> adminsControllerProvider = AsyncNotifierProvider<AdminsController, List<AdminAccount>>(AdminsController.new);

final AsyncNotifierProvider<AuthController, String?> authControllerProvider = AsyncNotifierProvider<AuthController, String?>(AuthController.new);

final NotifierProvider<PaymentsController, bool> paymentsControllerProvider = NotifierProvider<PaymentsController, bool>(PaymentsController.new);

final AsyncNotifierProvider<ShopsController, List<Shop>> shopsControllerProvider = AsyncNotifierProvider<ShopsController, List<Shop>>(ShopsController.new);

final AsyncNotifierProvider<TabletsController, List<Tablet>> tabletsControllerProvider = AsyncNotifierProvider<TabletsController, List<Tablet>>(TabletsController.new);

final AutoDisposeFutureProviderFamily<List<ShopPayment>, PaymentPeriod> paymentsProvider = FutureProvider.autoDispose.family<List<ShopPayment>, PaymentPeriod>(
  (Ref ref, PaymentPeriod period) => ref.read(adminRepositoryProvider).readPayments(from: period.from(DateTime.now())),
);

final AutoDisposeFutureProviderFamily<List<ShopPayment>, String> shopPaymentsProvider = FutureProvider.autoDispose.family<List<ShopPayment>, String>(
  (Ref ref, String shopId) => ref.read(adminRepositoryProvider).readPayments(shopId: shopId),
);

final AutoDisposeFutureProviderFamily<List<DaySales>, String> shopSalesProvider = FutureProvider.autoDispose.family<List<DaySales>, String>(
  (Ref ref, String shopId) => ref.read(adminRepositoryProvider).readShopSales(shopId, days: ShopsController.salesDays),
);

void refreshAll(void Function(ProviderOrFamily provider) invalidate) {
  invalidate(adminsControllerProvider);
  invalidate(paymentsProvider);
  invalidate(shopPaymentsProvider);
  invalidate(shopSalesProvider);
  invalidate(shopsControllerProvider);
  invalidate(tabletsControllerProvider);
}

String problemOf(Object error) => error is SupabaseException ? error.message : 'Could not reach the server. Check the internet and try again.';
