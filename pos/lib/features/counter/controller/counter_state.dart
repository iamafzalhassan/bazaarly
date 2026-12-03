import 'dart:math';

import '../../../models/cart_line.dart';
import '../../../models/customer_account.dart';
import '../../../models/price_tier.dart';
import '../../../models/quote.dart';
import '../../../models/sale.dart';
import 'cart_line_serials.dart';

class CounterState {
  static const CounterState empty = CounterState(lines: <CartLine>[], tier: PriceTier.retail);

  final int exchangeCreditOwedCents;

  final List<CartLine> lines;

  final CustomerAccount? account;

  final PriceTier tier;

  final Quote? quote;

  final Sale? exchange;
  final Sale? lastSale;

  const CounterState({this.exchangeCreditOwedCents = 0, required this.lines, this.account, required this.tier, this.quote, this.exchange, this.lastSale});

  bool get isEmpty => lines.isEmpty;
  bool get isExchange => exchange != null;

  int get exchangeCents => exchange?.totalCents ?? 0;
  int get firstLineNeedingSerials => lines.indexWhere((CartLine line) => line.needsSerials);
  int get subtotalCents => lines.fold(0, (int sum, CartLine line) => sum + line.amountCents);

  String? get duplicateSerial {
    final Set<String> seen = <String>{};
    for (final CartLine line in lines) {
      for (final String serial in line.serials) {
        if (!seen.add(serial)) return serial;
      }
    }
    return null;
  }

  CounterState copyWith({List<CartLine>? lines, PriceTier? tier}) =>
      CounterState(exchangeCreditOwedCents: exchangeCreditOwedCents, lines: lines ?? this.lines, account: account, tier: tier ?? this.tier, quote: quote, exchange: exchange, lastSale: lastSale);

  int exchangeToAccountCents(int totalCents) => min(max(0, exchangeCents - totalCents), exchangeCreditOwedCents);

  CounterState withAccount(CustomerAccount? value) => CounterState(exchangeCreditOwedCents: exchangeCreditOwedCents, lines: lines, account: value, tier: tier, quote: quote, exchange: exchange, lastSale: lastSale);
}
