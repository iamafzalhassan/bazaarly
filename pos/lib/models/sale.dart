import 'dart:math';

import 'cart_line.dart';
import 'customer.dart';
import 'payment_method.dart';
import 'price_tier.dart';
import 'sale_kind.dart';
import 'tax_mode.dart';
import 'tender.dart';

class Sale {
  static const String exchangeReference = 'EXCHANGE';

  final int discountCents;
  final int subtotalCents;
  final int totalCents;
  final int vatCents;

  final String id;
  final String note;
  final String number;
  final String staffName;
  final String? originalSaleId;

  final List<CartLine> lines;
  final List<Tender> tenders;

  final Customer? customer;

  final DateTime createdAt;

  final PriceTier tier;

  final SaleKind kind;

  const Sale({
    required this.discountCents,
    required this.subtotalCents,
    required this.totalCents,
    this.vatCents = 0,
    required this.id,
    this.note = '',
    required this.number,
    this.staffName = '',
    this.originalSaleId,
    required this.lines,
    required this.tenders,
    this.customer,
    required this.createdAt,
    required this.tier,
    required this.kind,
  });

  bool get hasVatExemptLines => lines.any((CartLine line) => line.isVatExempt);
  bool get isReturn => kind == SaleKind.saleReturn;

  int get changeCents => max(0, tenderedCents - totalCents);
  int get creditCents => tenders.where((Tender tender) => tender.method == PaymentMethod.credit).fold(0, (int sum, Tender tender) => sum + tender.amountCents);
  int get printableVatCents => vatCents > 0 || hasVatExemptLines ? vatCents : TaxMode.vatInside(totalCents);
  int get tenderedCents => tenders.fold(0, (int sum, Tender tender) => sum + tender.amountCents);

  String get customerName => customer?.name ?? '';

  static int vatOf({required List<CartLine> lines, required int subtotalCents, required int totalCents}) {
    final int taxableCents = lines.where((CartLine line) => !line.isVatExempt).fold(0, (int sum, CartLine line) => sum + line.amountCents);
    final int discountedCents = subtotalCents == 0 ? taxableCents : (taxableCents * totalCents + subtotalCents ~/ 2) ~/ subtotalCents;
    return TaxMode.vatInside(discountedCents);
  }

  int appliedCentsAt(int index) {
    final Tender tender = tenders[index];
    if (!tender.method.isCash) return tender.amountCents;
    int unappliedChange = changeCents;
    for (int later = tenders.length - 1; later > index && unappliedChange > 0; later--) {
      if (tenders[later].method.isCash) unappliedChange -= min(unappliedChange, tenders[later].amountCents);
    }
    return tender.amountCents - min(unappliedChange, tender.amountCents);
  }

  Sale stamped({required String number, List<Tender>? tenders, required DateTime createdAt}) => Sale(
    discountCents: discountCents,
    subtotalCents: subtotalCents,
    totalCents: totalCents,
    vatCents: vatCents,
    id: id,
    note: note,
    number: number,
    staffName: staffName,
    originalSaleId: originalSaleId,
    lines: lines,
    tenders: tenders ?? this.tenders,
    customer: customer,
    createdAt: createdAt,
    tier: tier,
    kind: kind,
  );

  @override
  String toString() => 'Sale($number)';
}
