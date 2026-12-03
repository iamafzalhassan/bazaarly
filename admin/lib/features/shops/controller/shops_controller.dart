import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../core/csv/csv_codec.dart';
import '../../../models/shop.dart';
import '../../../models/shop_status.dart';

class ShopsController extends AsyncNotifier<List<Shop>> {
  static const int salesDays = 30;

  static const Uuid _uuid = Uuid();

  static final DateFormat _dayFormat = DateFormat('yyyy-MM-dd');

  void exportShops(List<Shop> shops) => ref
      .read(downloadSourceProvider)
      .saveCsv(
        csv: CsvCodec.encode(<List<Object?>>[
          <Object?>['SHOP', 'EMAIL', 'PHONES', 'ADDRESS', 'STATUS', 'PLAN', 'MONTHLY FEE', 'PAID UNTIL', 'OVERDUE', 'TABLETS', 'LOCKED TABLETS', 'LAST SYNC', 'SALES 30 DAYS', 'BILLS 30 DAYS', 'JOINED'],
          for (final Shop shop in shops)
            <Object?>[
              shop.displayName,
              shop.email,
              shop.phones.join(' / '),
              shop.address,
              shop.status.label.toUpperCase(),
              shop.plan,
              CsvCodec.cents(shop.monthlyFeeCents),
              shop.paidUntil == null ? '' : _dayFormat.format(shop.paidUntil!),
              shop.isOverdue ? 'YES' : 'NO',
              shop.tablets,
              shop.lockedTablets,
              shop.lastSeen == null ? '' : _dayFormat.format(shop.lastSeen!),
              CsvCodec.cents(shop.sales30dCents),
              shop.bills30d,
              _dayFormat.format(shop.joinedAt),
            ],
        ]),
        fileName: 'bazaarly-shops-${_dayFormat.format(DateTime.now())}.csv',
      );

  String newRequestId() => _uuid.v4();

  Future<String?> recordPayment(Shop shop, {required int amountCents, required String method, required int months, required String note, required String requestId}) async {
    try {
      await ref.read(adminRepositoryProvider).recordPayment(shop.id, amountCents: amountCents, method: method, months: months, note: note, requestId: requestId);
    } catch (error) {
      return problemOf(error);
    }
    ref.invalidate(paymentsProvider);
    ref.invalidate(shopPaymentsProvider(shop.id));
    await reload();
    return null;
  }

  Future<String?> savePlan(Shop shop, {required int monthlyFeeCents, required String note, required String plan}) async {
    try {
      await ref.read(adminRepositoryProvider).savePlan(shop.id, monthlyFeeCents: monthlyFeeCents, note: note, plan: plan);
    } catch (error) {
      return problemOf(error);
    }
    await reload();
    return null;
  }

  Future<String?> setStatus(Shop shop, ShopStatus status) async {
    try {
      await ref.read(adminRepositoryProvider).setStatus(shop.id, status);
    } catch (error) {
      return problemOf(error);
    }
    await reload();
    return null;
  }

  Future<void> reload() async {
    ref.invalidate(shopSalesProvider);
    state = await AsyncValue.guard(ref.read(adminRepositoryProvider).readShops);
  }

  @override
  Future<List<Shop>> build() => ref.read(adminRepositoryProvider).readShops();
}
