import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../data/repositories/purchases_repository.dart';
import '../../../models/consigned_stock.dart';
import '../../../models/consignment_statement.dart';
import '../../../models/purchase.dart';
import '../../../models/purchase_line.dart';
import '../../../models/purchase_order.dart';
import '../../../models/report_period.dart';

final Provider<PurchasesRepository> purchasesRepositoryProvider = Provider<PurchasesRepository>((Ref ref) => PurchasesRepository(ref.watch(sqfliteSourceProvider)));

final AutoDisposeFutureProviderFamily<List<ConsignedStock>, String> supplierConsignedProvider = FutureProvider.autoDispose.family<List<ConsignedStock>, String>(
  (Ref ref, String supplierId) => ref.read(purchasesRepositoryProvider).readConsigned(supplierId),
);

final AutoDisposeFutureProviderFamily<ConsignmentStatement, ({ReportRange range, String supplierId})> consignmentStatementProvider = FutureProvider.autoDispose.family<ConsignmentStatement, ({ReportRange range, String supplierId})>(
  (Ref ref, ({ReportRange range, String supplierId}) key) => ref.read(purchasesRepositoryProvider).readConsignmentStatement(key.supplierId, from: key.range.from, to: key.range.to),
);

final AutoDisposeFutureProviderFamily<Map<String, int>, String> supplierLastCostsProvider = FutureProvider.autoDispose.family<Map<String, int>, String>(
  (Ref ref, String supplierId) => ref.read(purchasesRepositoryProvider).readLastCosts(supplierId),
);

final AutoDisposeFutureProviderFamily<List<PurchaseLine>, String> purchaseLinesProvider = FutureProvider.autoDispose.family<List<PurchaseLine>, String>(
  (Ref ref, String purchaseId) => ref.read(purchasesRepositoryProvider).readLines(purchaseId),
);

final AutoDisposeFutureProviderFamily<List<PurchaseOrder>, String> supplierOrdersProvider = FutureProvider.autoDispose.family<List<PurchaseOrder>, String>(
  (Ref ref, String supplierId) => ref.read(purchasesRepositoryProvider).readOrders(supplierId),
);

final AutoDisposeFutureProviderFamily<List<Purchase>, String> supplierPurchasesProvider = FutureProvider.autoDispose.family<List<Purchase>, String>(
  (Ref ref, String supplierId) => ref.read(purchasesRepositoryProvider).readPurchases(supplierId),
);
