import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/csv/csv_codec.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../escpos/label_builder.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item.dart';
import '../../../models/item_unit.dart';
import '../../../models/shop_profile.dart';
import '../../../models/stock_location.dart';
import '../../../models/stock_reason.dart';
import '../../../models/stock_take.dart';
import '../../../printing/bill_text.dart';
import '../../../printing/print_outcome.dart';
import 'label_printer_provider.dart';
import 'stock_take_providers.dart';

class ItemsController extends AsyncNotifier<List<CatalogueEntry>> {
  static const int _firstCode = 100001;
  static const int _lastCode = 999999;

  Future<List<Item>> assignCodes(List<Item> items) async {
    final List<CatalogueEntry> entries = await ref.read(itemsRepositoryProvider).readCatalogue();
    int next = entries.map((CatalogueEntry entry) => _generatedCode(entry.item.code)).fold(_firstCode - 1, (int highest, int code) => math.max(highest, code)) + 1;
    final List<Item> fresh = <Item>[
      for (final Item item in items)
        if (item.code.isEmpty) item.copyWith(code: '${next++}'),
    ];
    if (fresh.isEmpty) return items;
    if (next - 1 > _lastCode) throw StateError('No item codes left');
    try {
      await ref.read(itemsRepositoryProvider).saveCodes(fresh);
    } finally {
      await _reload();
    }
    final Map<String, Item> freshById = <String, Item>{for (final Item item in fresh) item.id: item};
    return <Item>[for (final Item item in items) freshById[item.id] ?? item];
  }

  Future<void> changePrices(List<Item> items, int basisPoints) async {
    try {
      await ref.read(itemsRepositoryProvider).saveUnits(<Item>[for (final Item item in items) item.copyWith(units: item.units.map((ItemUnit unit) => unit.scaled(basisPoints)).toList())]);
    } finally {
      await _reload();
    }
    logActivity(ref, 'PRICES CHANGED', '${items.length} ITEMS BY ${(basisPoints / 100).asQty}%');
  }

  Future<String> groupFor(Item item) async {
    if (item.hasGroup) return item.groupId;
    final String groupId = ref.read(itemsRepositoryProvider).newId();
    await ref.read(itemsRepositoryProvider).save(item.copyWith(groupId: groupId));
    await _reload();
    return groupId;
  }

  Future<void> moveStock(String itemId, int qtyMilli, StockReason reason, {StockLocation location = StockLocation.shop}) async {
    await ref.read(itemsRepositoryProvider).moveStock(itemId, qtyMilli, reason, location: location);
    await _reload();
  }

  String newId() => ref.read(itemsRepositoryProvider).newId();

  Future<PrintOutcome> printLabels(List<ItemLabel> labels, {int copies = 1}) => ref.read(labelPrinterProvider).print(copies: copies, labels: labels, shopName: ref.read(settingsControllerProvider).name);

  Future<void> save(Item item, {int openingStockMilli = 0}) async {
    await ref.read(itemsRepositoryProvider).save(item, openingStockMilli: openingStockMilli);
    await _reload();
  }

  Future<StockTake> saveStockTake(List<StockTakeLine> lines, StockLocation location) async {
    final String staffName = currentStaffName(ref);
    final StockTake take = await ref.read(itemsRepositoryProvider).saveStockTake(deviceLetter: ref.read(settingsControllerProvider).deviceId, lines: lines, location: location, staffName: staffName.isEmpty ? 'OWNER' : staffName);
    logActivity(ref, 'STOCK TAKE', '${take.number} ${take.lines.length} COUNTED, ${take.differentCount} DIFFERENT, ${take.valueCents.asAmount}');
    ref.invalidate(stockTakesProvider);
    await _reload();
    return take;
  }

  Future<String?> exportCountSheet(List<CatalogueEntry> entries, StockLocation location) async => ref
      .read(fileExportSourceProvider)
      .saveCsv(
        csv: await CsvCodec.encodeInBackground(<List<Object?>>[
          <Object?>['ITEM', 'CODE', 'UNIT', 'IN ${location.label.toUpperCase()} NOW', 'COUNTED'],
          for (final CatalogueEntry entry in entries) <Object?>[entry.item.name, entry.item.code, entry.item.baseUnit.name, CsvCodec.milli(location == StockLocation.godown ? entry.godownMilli : entry.stockMilli), ''],
        ]),
        fileName: 'bazaarly-count-sheet-${location.name}-${DateTime.now().millisecondsSinceEpoch}.csv',
      );

  Future<bool> sharePriceList(List<Item> items, {required bool isWholesale}) {
    final ShopProfile profile = ref.read(settingsControllerProvider);
    return ref
        .read(whatsAppSourceProvider)
        .open(
          phone: profile.printablePhones.firstOrNull ?? '',
          text: BillText.forPriceList(profile, items, isWholesale: isWholesale),
        );
  }

  Future<bool> shareReorderList(List<CatalogueEntry> entries) {
    final ShopProfile profile = ref.read(settingsControllerProvider);
    return ref.read(whatsAppSourceProvider).open(phone: profile.printablePhones.firstOrNull ?? '', text: BillText.forReorder(profile, entries));
  }

  Future<void> transfer(String itemId, int qtyMilli, {required StockLocation from, required StockLocation to}) async {
    await ref.read(itemsRepositoryProvider).transfer(itemId, qtyMilli, from: from, to: to);
    await _reload();
  }

  int _generatedCode(String code) {
    final int? number = code.length == '$_firstCode'.length ? int.tryParse(code) : null;
    return number != null && number >= _firstCode && number <= _lastCode ? number : 0;
  }

  Future<void> _reload() async => state = AsyncData<List<CatalogueEntry>>(await ref.read(itemsRepositoryProvider).readCatalogue());

  @override
  Future<List<CatalogueEntry>> build() => ref.read(itemsRepositoryProvider).readCatalogue();
}
