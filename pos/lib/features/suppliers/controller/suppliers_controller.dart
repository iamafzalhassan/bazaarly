import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/consignment_statement.dart';
import '../../../models/item.dart';
import '../../../models/item_unit.dart';
import '../../../models/purchase_line.dart';
import '../../../models/purchase_order.dart';
import '../../../models/stock_location.dart';
import '../../../models/supplier.dart';
import '../../../models/supplier_account.dart';
import '../../../models/tax_mode.dart';
import '../../../models/tender.dart';
import '../../../printing/bill_text.dart';
import '../../cheques/providers/issued_cheques_providers.dart';
import '../providers/purchasing_providers.dart';

class SuppliersController extends AsyncNotifier<List<SupplierAccount>> {
  Future<void> addOwed(Supplier supplier, {required int amountCents, required String note}) async {
    await ref.read(suppliersRepositoryProvider).addOwed(supplier, amountCents: amountCents, note: note);
    logActivity(ref, 'SUPPLIER BILL', '${supplier.name} ${amountCents.asAmount} $note'.trim());
    await _reload(supplier.id);
  }

  Future<void> cancelOrder(Supplier supplier, PurchaseOrder order) async {
    await ref.read(purchasesRepositoryProvider).cancelOrder(order.id);
    logActivity(ref, 'ORDER CANCELLED', '${order.number} ${supplier.name}');
    ref.invalidate(supplierOrdersProvider(supplier.id));
  }

  Future<PurchaseOrder> createOrder(Supplier supplier, {required String note, required List<PurchaseLine> lines}) async {
    final PurchaseOrder order = await ref.read(purchasesRepositoryProvider).createOrder(supplier, deviceLetter: ref.read(settingsControllerProvider).deviceId, lines: lines, note: note);
    logActivity(ref, 'PURCHASE ORDER', '${order.number} ${supplier.name}');
    ref.invalidate(supplierOrdersProvider(supplier.id));
    return order;
  }

  String newId() => ref.read(suppliersRepositoryProvider).newId();

  Future<void> pay(Supplier supplier, {required int amountCents, required String note, Tender? cheque}) async {
    if (cheque == null) await ensureDayOpen(ref);
    await ref.read(suppliersRepositoryProvider).pay(supplier, amountCents: amountCents, cheque: cheque, note: note);
    logActivity(ref, 'PAID SUPPLIER', '${supplier.name} ${amountCents.asAmount} $note'.trim());
    if (cheque != null) ref.invalidate(issuedChequesControllerProvider);
    await _reload(supplier.id);
  }

  Future<void> receive({
    String batch = '',
    DateTime? expiry,
    bool isConsignment = false,
    required int extrasCents,
    required int qtyMilli,
    required int unitCostCents,
    required Item item,
    required ItemUnit unit,
    required StockLocation location,
    Supplier? supplier,
  }) async {
    await ref
        .read(suppliersRepositoryProvider)
        .receive(batch: batch, expiry: expiry, extrasCents: extrasCents, isConsignment: isConsignment, item: item, location: location, qtyMilli: qtyMilli, supplier: supplier, unit: unit, unitCostCents: unitCostCents);
    ref.invalidate(itemsControllerProvider);
    if (supplier != null && isConsignment) ref.invalidate(supplierConsignedProvider(supplier.id));
    await _reload(supplier?.id);
  }

  Future<void> receiveInvoice(
    Supplier supplier, {
    required bool isConsignment,
    int discountCents = 0,
    int freightCents = 0,
    int vatCents = 0,
    required String invoiceNo,
    required List<PurchaseLine> lines,
    required StockLocation location,
    String? orderId,
  }) async {
    await ref
        .read(purchasesRepositoryProvider)
        .save(
          supplier,
          discountCents: discountCents,
          freightCents: freightCents,
          invoiceNo: invoiceNo,
          isConsignment: isConsignment,
          isVatInCost: ref.read(settingsControllerProvider).taxMode != TaxMode.vat,
          lines: lines,
          location: location,
          orderId: orderId,
          vatCents: vatCents,
        );
    final int totalCents = lines.fold(0, (int sum, PurchaseLine line) => sum + line.totalCents) - discountCents + freightCents + vatCents;
    logActivity(ref, isConsignment ? 'CONSIGNMENT RECEIVED' : 'SUPPLIER INVOICE', '${supplier.name} $invoiceNo ${totalCents.asAmount}');
    ref.invalidate(itemsControllerProvider);
    ref.invalidate(supplierPurchasesProvider(supplier.id));
    if (orderId != null) ref.invalidate(supplierOrdersProvider(supplier.id));
    if (isConsignment) ref.invalidate(supplierConsignedProvider(supplier.id));
    await _reload(supplier.id);
  }

  Future<void> returnConsignment(Supplier supplier, {required Map<String, int> qtyMilliByItem, required StockLocation location}) async {
    await ref.read(purchasesRepositoryProvider).returnConsignment(supplier, location: location, qtyMilliByItem: qtyMilliByItem);
    logActivity(ref, 'CONSIGNMENT RETURNED', '${supplier.name} ${qtyMilliByItem.length} ${qtyMilliByItem.length == 1 ? 'ITEM' : 'ITEMS'}');
    ref.invalidate(itemsControllerProvider);
    ref.invalidate(supplierConsignedProvider(supplier.id));
    await _reload(supplier.id);
  }

  Future<void> save(Supplier supplier, {int openingBalanceCents = 0}) async {
    await ref.read(suppliersRepositoryProvider).save(supplier, openingBalanceCents: openingBalanceCents);
    await _reload(supplier.id);
  }

  Future<void> sendBack(Supplier supplier, {required String referenceNo, required List<PurchaseLine> lines, required StockLocation location}) async {
    await ref.read(purchasesRepositoryProvider).sendBack(supplier, lines: lines, location: location, referenceNo: referenceNo);
    final int totalCents = lines.fold(0, (int sum, PurchaseLine line) => sum + line.totalCents);
    logActivity(ref, 'DEBIT NOTE', '${supplier.name} $referenceNo ${totalCents.asAmount}'.trim());
    ref.invalidate(itemsControllerProvider);
    ref.invalidate(supplierConsignedProvider(supplier.id));
    ref.invalidate(supplierPurchasesProvider(supplier.id));
    await _reload(supplier.id);
  }

  Future<bool> sendOrder(Supplier supplier, PurchaseOrder order) => ref.read(whatsAppSourceProvider).open(phone: supplier.phone, text: BillText.forPurchaseOrder(ref.read(settingsControllerProvider), supplier, order));

  Future<bool> sendStatement(Supplier supplier, ConsignmentStatement statement, String period) =>
      ref.read(whatsAppSourceProvider).open(phone: supplier.phone, text: BillText.forConsignment(ref.read(settingsControllerProvider), supplier, statement, period));

  Future<void> _reload(String? supplierId) async {
    if (supplierId != null) ref.invalidate(supplierLedgerProvider(supplierId));
    state = AsyncData<List<SupplierAccount>>(await ref.read(suppliersRepositoryProvider).readAccounts());
  }

  @override
  Future<List<SupplierAccount>> build() => ref.read(suppliersRepositoryProvider).readAccounts();
}
