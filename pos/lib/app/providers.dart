import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/auth_repository.dart';
import '../data/repositories/cheques_repository.dart';
import '../data/repositories/cloud_repository.dart';
import '../data/repositories/customers_repository.dart';
import '../data/repositories/day_repository.dart';
import '../data/repositories/held_bills_repository.dart';
import '../data/repositories/items_repository.dart';
import '../data/repositories/printer_repository.dart';
import '../data/repositories/repairs_repository.dart';
import '../data/repositories/reports_repository.dart';
import '../data/repositories/sales_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/staff_repository.dart';
import '../data/repositories/suppliers_repository.dart';
import '../data/sources/bluetooth_printer_source.dart';
import '../data/sources/file_export_source.dart';
import '../data/sources/preferences_source.dart';
import '../data/sources/secure_storage_source.dart';
import '../data/sources/sqflite_source.dart';
import '../data/sources/supabase_source.dart';
import '../data/sources/whatsapp_source.dart';
import '../features/bills/controller/bills_controller.dart';
import '../features/cheques/controller/cheques_controller.dart';
import '../features/cheques/providers/issued_cheques_providers.dart';
import '../features/counter/controller/counter_controller.dart';
import '../features/counter/controller/counter_state.dart';
import '../features/counter/controller/held_bills_controller.dart';
import '../features/customers/controller/customers_controller.dart';
import '../features/items/controller/items_controller.dart';
import '../features/repairs/controller/repairs_controller.dart';
import '../features/reports/controller/reports_export_controller.dart';
import '../features/settings/controller/cloud_controller.dart';
import '../features/settings/controller/cloud_state.dart';
import '../features/settings/controller/printer_controller.dart';
import '../features/settings/controller/printer_setup_state.dart';
import '../features/settings/controller/settings_controller.dart';
import '../features/settings/controller/staff_controller.dart';
import '../features/setup/controller/setup_controller.dart';
import '../features/shell/controller/owner_session_controller.dart';
import '../features/suppliers/controller/suppliers_controller.dart';
import '../features/suppliers/providers/purchasing_providers.dart';
import '../features/today/controller/today_controller.dart';
import '../features/today/controller/today_state.dart';
import '../models/catalogue_entry.dart';
import '../models/cheque.dart';
import '../models/customer_account.dart';
import '../models/day_closed_exception.dart';
import '../models/held_bill.dart';
import '../models/ledger_entry.dart';
import '../models/payment_method.dart';
import '../models/repair_job.dart';
import '../models/sale.dart';
import '../models/sale_summary.dart';
import '../models/shop_profile.dart';
import '../models/staff_member.dart';
import '../models/supplier_account.dart';
import '../models/tender.dart';
import '../printing/bill_printer.dart';

final Provider<PreferencesSource> preferencesSourceProvider = Provider<PreferencesSource>((Ref ref) => throw UnimplementedError('preferencesSourceProvider must be overridden in main'));

final Provider<SecureStorageSource> secureStorageSourceProvider = Provider<SecureStorageSource>((Ref ref) => SecureStorageSource());

final Provider<SqfliteSource> sqfliteSourceProvider = Provider<SqfliteSource>((Ref ref) {
  final SqfliteSource source = SqfliteSource();
  ref.onDispose(source.close);
  return source;
});

final Provider<BluetoothPrinterSource> bluetoothPrinterSourceProvider = Provider<BluetoothPrinterSource>((Ref ref) => BluetoothPrinterSource());

final Provider<WhatsAppSource> whatsAppSourceProvider = Provider<WhatsAppSource>((Ref ref) => WhatsAppSource());

final Provider<FileExportSource> fileExportSourceProvider = Provider<FileExportSource>((Ref ref) => FileExportSource());

final Provider<SupabaseSource> supabaseSourceProvider = Provider<SupabaseSource>((Ref ref) {
  final SupabaseSource source = SupabaseSource();
  ref.onDispose(source.close);
  return source;
});

final Provider<AuthRepository> authRepositoryProvider = Provider<AuthRepository>((Ref ref) => AuthRepository(ref.watch(secureStorageSourceProvider)));

final Provider<ChequesRepository> chequesRepositoryProvider = Provider<ChequesRepository>((Ref ref) => ChequesRepository(ref.watch(sqfliteSourceProvider)));

final Provider<CloudRepository> cloudRepositoryProvider = Provider<CloudRepository>(
  (Ref ref) => CloudRepository(ref.watch(preferencesSourceProvider), ref.watch(secureStorageSourceProvider), ref.watch(sqfliteSourceProvider), ref.watch(supabaseSourceProvider)),
);

final Provider<CustomersRepository> customersRepositoryProvider = Provider<CustomersRepository>((Ref ref) => CustomersRepository(ref.watch(sqfliteSourceProvider)));

final Provider<DayRepository> dayRepositoryProvider = Provider<DayRepository>((Ref ref) => DayRepository(ref.watch(sqfliteSourceProvider)));

final Provider<HeldBillsRepository> heldBillsRepositoryProvider = Provider<HeldBillsRepository>((Ref ref) => HeldBillsRepository(ref.watch(sqfliteSourceProvider)));

final Provider<ItemsRepository> itemsRepositoryProvider = Provider<ItemsRepository>((Ref ref) => ItemsRepository(ref.watch(sqfliteSourceProvider)));

final Provider<PrinterRepository> printerRepositoryProvider = Provider<PrinterRepository>((Ref ref) => PrinterRepository(ref.watch(bluetoothPrinterSourceProvider), ref.watch(preferencesSourceProvider)));

final Provider<RepairsRepository> repairsRepositoryProvider = Provider<RepairsRepository>((Ref ref) => RepairsRepository(ref.watch(preferencesSourceProvider), ref.watch(sqfliteSourceProvider)));

final Provider<ReportsRepository> reportsRepositoryProvider = Provider<ReportsRepository>((Ref ref) => ReportsRepository(ref.watch(sqfliteSourceProvider)));

final Provider<SalesRepository> salesRepositoryProvider = Provider<SalesRepository>((Ref ref) => SalesRepository(ref.watch(sqfliteSourceProvider)));

final Provider<SettingsRepository> settingsRepositoryProvider = Provider<SettingsRepository>((Ref ref) => SettingsRepository(ref.watch(preferencesSourceProvider)));

final Provider<StaffRepository> staffRepositoryProvider = Provider<StaffRepository>((Ref ref) => StaffRepository(ref.watch(sqfliteSourceProvider)));

final Provider<SuppliersRepository> suppliersRepositoryProvider = Provider<SuppliersRepository>((Ref ref) => SuppliersRepository(ref.watch(sqfliteSourceProvider)));

final Provider<BillPrinter> billPrinterProvider = Provider<BillPrinter>((Ref ref) => BillPrinter(ref.watch(printerRepositoryProvider)));

final AsyncNotifierProvider<BillsController, List<SaleSummary>> billsControllerProvider = AsyncNotifierProvider<BillsController, List<SaleSummary>>(BillsController.new);

final AsyncNotifierProvider<ChequesController, List<Cheque>> chequesControllerProvider = AsyncNotifierProvider<ChequesController, List<Cheque>>(ChequesController.new);

final NotifierProvider<CloudController, CloudState> cloudControllerProvider = NotifierProvider<CloudController, CloudState>(CloudController.new);

final NotifierProvider<CounterController, CounterState> counterControllerProvider = NotifierProvider<CounterController, CounterState>(CounterController.new);

final AsyncNotifierProvider<CustomersController, List<CustomerAccount>> customersControllerProvider = AsyncNotifierProvider<CustomersController, List<CustomerAccount>>(CustomersController.new);

final AsyncNotifierProvider<HeldBillsController, List<HeldBill>> heldBillsControllerProvider = AsyncNotifierProvider<HeldBillsController, List<HeldBill>>(HeldBillsController.new);

final AutoDisposeFutureProviderFamily<List<LedgerEntry>, String> supplierLedgerProvider = FutureProvider.autoDispose.family<List<LedgerEntry>, String>(
  (Ref ref, String supplierId) => ref.read(suppliersRepositoryProvider).readLedger(supplierId),
);

final AutoDisposeFutureProviderFamily<Map<String, int>, String> returnedProvider = FutureProvider.autoDispose.family<Map<String, int>, String>((Ref ref, String saleId) => ref.read(salesRepositoryProvider).returnedQuantities(saleId));

final AutoDisposeFutureProviderFamily<Sale?, String> saleProvider = FutureProvider.autoDispose.family<Sale?, String>((Ref ref, String saleId) => ref.read(salesRepositoryProvider).readSale(saleId));

final AutoDisposeFutureProviderFamily<List<LedgerEntry>, String> ledgerProvider = FutureProvider.autoDispose.family<List<LedgerEntry>, String>((Ref ref, String customerId) => ref.read(customersRepositoryProvider).readLedger(customerId));

final AsyncNotifierProvider<ItemsController, List<CatalogueEntry>> itemsControllerProvider = AsyncNotifierProvider<ItemsController, List<CatalogueEntry>>(ItemsController.new);

final NotifierProvider<OwnerSessionController, StaffMember?> ownerSessionControllerProvider = NotifierProvider<OwnerSessionController, StaffMember?>(OwnerSessionController.new);

final NotifierProvider<PrinterController, PrinterSetupState> printerControllerProvider = NotifierProvider<PrinterController, PrinterSetupState>(PrinterController.new);

final AsyncNotifierProvider<RepairsController, List<RepairJob>> repairsControllerProvider = AsyncNotifierProvider<RepairsController, List<RepairJob>>(RepairsController.new);

final NotifierProvider<SettingsController, ShopProfile> settingsControllerProvider = NotifierProvider<SettingsController, ShopProfile>(SettingsController.new);

final NotifierProvider<SetupController, ShopProfile> setupControllerProvider = NotifierProvider<SetupController, ShopProfile>(SetupController.new);

final AsyncNotifierProvider<StaffController, List<StaffMember>> staffControllerProvider = AsyncNotifierProvider<StaffController, List<StaffMember>>(StaffController.new);

final AsyncNotifierProvider<SuppliersController, List<SupplierAccount>> suppliersControllerProvider = AsyncNotifierProvider<SuppliersController, List<SupplierAccount>>(SuppliersController.new);

final AsyncNotifierProvider<TodayController, TodayState> todayControllerProvider = AsyncNotifierProvider<TodayController, TodayState>(TodayController.new);

final FutureProvider<bool> dayClosedProvider = FutureProvider<bool>((Ref ref) {
  final DateTime now = DateTime.now();
  final Timer timer = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.read(dayRepositoryProvider).isClosed(now);
});

void refreshLedgers(Ref ref) {
  ref.invalidate(billsControllerProvider);
  ref.invalidate(dayClosedProvider);
  ref.invalidate(chequesControllerProvider);
  ref.invalidate(customersControllerProvider);
  ref.invalidate(itemsControllerProvider);
  ref.invalidate(issuedChequesControllerProvider);
  ref.invalidate(itemProfitProvider);
  ref.invalidate(ledgerProvider);
  ref.invalidate(returnedProvider);
  ref.invalidate(saleProvider);
  ref.invalidate(stockHealthProvider);
  ref.invalidate(supplierConsignedProvider);
  ref.invalidate(supplierLedgerProvider);
  ref.invalidate(supplierPurchasesProvider);
  ref.invalidate(suppliersControllerProvider);
  ref.invalidate(todayControllerProvider);
}

Future<void> ensureDayOpen(Ref ref) async {
  if (await ref.read(dayRepositoryProvider).isClosed(DateTime.now())) throw const DayClosedException();
}

String currentStaffName(Ref ref) => ref.read(ownerSessionControllerProvider)?.name ?? '';

void logActivity(Ref ref, String action, String detail) {
  final String name = currentStaffName(ref);
  ref.read(staffRepositoryProvider).log(action: action, detail: detail, staffName: name.isEmpty ? StaffMember.owner.name : name).ignore();
}

Future<String> nextFreeBillNumber(Ref ref) async {
  while (await ref.read(salesRepositoryProvider).isNumberTaken(ref.read(settingsRepositoryProvider).pendingBillNumber)) {
    await ref.read(settingsRepositoryProvider).commitPendingBillNumber();
  }
  return ref.read(settingsRepositoryProvider).pendingBillNumber;
}

Future<int?> accountBalanceFor(Ref ref, Sale sale) async {
  final String? customerId = sale.customer?.id;
  if (customerId == null || !sale.tenders.any((Tender tender) => tender.method == PaymentMethod.credit)) return null;
  return ref.read(customersRepositoryProvider).readBalance(customerId);
}
