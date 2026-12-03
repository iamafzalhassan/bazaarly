import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/cart_line.dart';
import '../../../models/customer.dart';
import '../../../models/price_tier.dart';
import '../../../models/quote.dart';
import '../../../models/quote_status.dart';
import '../../../models/sale.dart';
import '../../../models/sale_kind.dart';
import '../../../models/shop_profile.dart';
import '../../../models/tax_mode.dart';
import '../../../models/tender.dart';
import '../../../printing/bill_text.dart';
import '../../../printing/print_outcome.dart';
import 'quotes_providers.dart';

class QuotesController extends AsyncNotifier<List<Quote>> {
  static Sale asSale(Quote quote, ShopProfile profile) => Sale(
    discountCents: 0,
    subtotalCents: quote.totalCents,
    totalCents: quote.totalCents,
    vatCents: profile.taxMode == TaxMode.vat ? Sale.vatOf(lines: quote.lines, subtotalCents: quote.totalCents, totalCents: quote.totalCents) : 0,
    id: quote.id,
    number: quote.number,
    lines: quote.lines,
    tenders: const <Tender>[],
    customer: quote.customer,
    createdAt: quote.createdAt,
    tier: quote.tier,
    kind: SaleKind.sale,
  );

  Future<Quote> create({required String label, required List<CartLine> lines, Customer? customer, required int validDays, required PriceTier tier}) async {
    final Quote quote = await ref.read(quotesRepositoryProvider).create(label: label, lines: lines, customer: customer, validDays: validDays, tier: tier);
    logActivity(ref, 'QUOTE', '${quote.number}  ${quote.label}');
    await _reload();
    return quote;
  }

  Future<void> markConverted(String id) async {
    await ref.read(quotesRepositoryProvider).setStatus(id, QuoteStatus.converted);
    await _reload();
  }

  Future<PrintOutcome> printQuote(Quote quote) {
    final ShopProfile profile = ref.read(settingsControllerProvider);
    return ref.read(billPrinterProvider).printQuote(profile: profile, sale: asSale(quote, profile), validUntil: quote.expiresAt);
  }

  Future<bool> sendOnWhatsApp(Quote quote) => ref.read(whatsAppSourceProvider).open(phone: quote.customer?.phone ?? '', text: BillText.forQuote(ref.read(settingsControllerProvider), quote));

  Future<void> _reload() async => state = AsyncData<List<Quote>>(await ref.read(quotesRepositoryProvider).readAll());

  @override
  Future<List<Quote>> build() => ref.read(quotesRepositoryProvider).readAll();
}
