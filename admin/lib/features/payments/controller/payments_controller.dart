import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/csv/csv_codec.dart';
import '../../../models/shop.dart';
import '../../../models/shop_payment.dart';

class PaymentsController extends Notifier<bool> {
  static final DateFormat _dayFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  void exportPayments(List<ShopPayment> payments, Map<String, Shop> shopsById, String periodLabel) => ref
      .read(downloadSourceProvider)
      .saveCsv(
        csv: CsvCodec.encode(<List<Object?>>[
          <Object?>['DATE', 'TIME', 'SHOP', 'EMAIL', 'AMOUNT', 'MONTHS', 'METHOD', 'PAID UNTIL', 'NOTE'],
          for (final ShopPayment payment in payments)
            <Object?>[
              _dayFormat.format(payment.createdAt),
              _timeFormat.format(payment.createdAt),
              shopsById[payment.shopId]?.displayName ?? 'REMOVED SHOP',
              shopsById[payment.shopId]?.email ?? '',
              CsvCodec.cents(payment.amountCents),
              payment.months,
              payment.method,
              _dayFormat.format(payment.paidUntil),
              payment.note,
            ],
        ]),
        fileName: 'bazaarly-payments-${periodLabel.toLowerCase().replaceAll(' ', '-')}-${_dayFormat.format(DateTime.now())}.csv',
      );

  @override
  bool build() => false;
}
