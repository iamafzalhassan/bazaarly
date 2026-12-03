import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/csv/csv_codec.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/utils/background.dart';
import '../../../data/repositories/items_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/sources/database_schema.dart';
import '../../../data/sources/file_import_source.dart';
import '../../../models/backup_file.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item.dart';
import '../../../models/item_import.dart';
import '../../../models/item_unit.dart';
import '../../../models/shop_profile.dart';
import '../../reports/controller/reports_export_controller.dart';

final Provider<FileImportSource> fileImportSourceProvider = Provider<FileImportSource>((Ref ref) => FileImportSource());

final NotifierProvider<DataController, bool> dataControllerProvider = NotifierProvider<DataController, bool>(DataController.new);

class DataController extends Notifier<bool> {
  static const String columnCode = 'CODE';
  static const String columnCost = 'COST';
  static const String columnDecimal = 'DECIMAL';
  static const String columnName = 'NAME';
  static const String columnReorder = 'REORDER';
  static const String columnRetail = 'RETAIL';
  static const String columnStock = 'STOCK';
  static const String columnTracksSerials = 'TRACK SERIALS';
  static const String columnUnit = 'UNIT';
  static const String columnVatExempt = 'VAT EXEMPT';
  static const String columnWholesale = 'WHOLESALE';
  static const String defaultUnit = 'PCS';

  static const List<String> header = <String>[columnName, columnCode, columnUnit, columnRetail, columnWholesale, columnCost, columnStock, columnReorder, columnDecimal, columnVatExempt, columnTracksSerials];

  static const Set<String> _yes = <String>{'1', 'TRUE', 'Y', 'YES'};

  ItemsRepository get _items => ref.read(itemsRepositoryProvider);

  Map<String, int> backupSummary(BackupFile backup) => <String, int>{
    'ITEMS': backup.countOf(DatabaseSchema.tableItems),
    'CUSTOMERS': backup.countOf(DatabaseSchema.tableCustomers),
    'SUPPLIERS': backup.countOf(DatabaseSchema.tableSuppliers),
    'BILLS AND RETURNS': backup.countOf(DatabaseSchema.tableSales),
    'CHEQUES': backup.countOf(DatabaseSchema.tableCheques),
    'EXPENSES': backup.countOf(DatabaseSchema.tableExpenses),
    'REPAIRS': backup.countOf(DatabaseSchema.tableRepairs),
    'PURCHASES': backup.countOf(DatabaseSchema.tablePurchases),
    'QUOTES': backup.countOf(DatabaseSchema.tableQuotes),
    'STAFF': backup.countOf(DatabaseSchema.tableStaff),
    'ALL RECORDS': backup.rowCount,
  };

  Future<String?> exportItemsCsv() async {
    final List<CatalogueEntry> entries = await _items.readCatalogue();
    final List<List<Object?>> rows = <List<Object?>>[
      header,
      for (final CatalogueEntry entry in entries)
        if (!entry.item.isArchived)
          <Object?>[
            entry.item.name,
            entry.item.code,
            entry.item.baseUnit.name,
            CsvCodec.cents(entry.item.baseUnit.retailCents),
            CsvCodec.cents(entry.item.baseUnit.wholesaleCents),
            CsvCodec.cents(entry.item.baseUnit.costCents),
            CsvCodec.milli(entry.stockMilli),
            CsvCodec.milli(entry.item.reorderMilli),
            entry.item.isDecimal ? 'YES' : 'NO',
            entry.item.isVatExempt ? 'YES' : 'NO',
            entry.item.tracksSerials ? 'YES' : 'NO',
          ],
    ];
    return ref.read(fileExportSourceProvider).saveCsv(csv: await CsvCodec.encodeInBackground(rows), fileName: 'bazaarly-items-${DateTime.now().toIso8601String().substring(0, 10)}.csv');
  }

  Future<void> importItems(ItemImportPlan plan) async {
    state = true;
    try {
      await _items.saveAll(<({int adjustmentMilli, int openingStockMilli, Item item})>[
        for (final ItemImportRow row in plan.rows) (adjustmentMilli: row.isNew ? 0 : row.stockChangeMilli, openingStockMilli: row.isNew ? row.stockChangeMilli : 0, item: row.item),
      ]);
      logActivity(ref, 'ITEMS IMPORTED', '${plan.newCount} NEW, ${plan.updatedCount} UPDATED');
    } finally {
      ref.invalidate(itemsControllerProvider);
      state = false;
    }
  }

  Future<BackupFile?> pickBackup() async {
    final Uint8List? bytes = await ref.read(fileImportSourceProvider).pickBytes(mimeTypes: FileImportSource.mimeJson);
    if (bytes == null) return null;
    return runInBackground(() => _decodeBackup(bytes));
  }

  Future<ItemImportPlan?> pickItemsCsv() async {
    final Uint8List? bytes = await ref.read(fileImportSourceProvider).pickBytes(mimeTypes: FileImportSource.mimeCsv);
    if (bytes == null) return null;
    final List<List<String>> rows = await runInBackground(() => CsvCodec.parse(utf8.decode(bytes, allowMalformed: true)));
    return _plan(rows, await _items.readCatalogue());
  }

  Future<void> restore(BackupFile backup) async {
    state = true;
    try {
      await ref.read(cloudRepositoryProvider).restoreAll(backup.tables);
      final Map<String, dynamic>? shop = backup.shop;
      if (shop != null) await ref.read(settingsRepositoryProvider).saveProfile(ShopProfile.fromJson(<String, dynamic>{...shop, 'deviceId': ref.read(settingsControllerProvider).deviceId}));
      final SettingsRepository settings = ref.read(settingsRepositoryProvider);
      await settings.skipPastSequence(await ref.read(cloudRepositoryProvider).highestSequence(settings.billNumberPrefix));
      logActivity(ref, 'BACKUP RESTORED', '${backup.rowCount} ROWS');
      _refreshAll();
    } finally {
      state = false;
    }
  }

  ItemImportPlan _plan(List<List<String>> rows, List<CatalogueEntry> catalogue) {
    if (rows.isEmpty) return _headerProblem('THE FILE IS EMPTY');
    final Map<String, int> columns = <String, int>{for (int index = 0; index < rows.first.length; index++) rows.first[index].trim().toUpperCase(): index};
    if (!columns.containsKey(columnName) || !columns.containsKey(columnRetail)) {
      return _headerProblem('THE FIRST ROW MUST NAME THE COLUMNS, WITH AT LEAST NAME AND RETAIL');
    }
    final Map<String, CatalogueEntry> byCode = <String, CatalogueEntry>{
      for (final CatalogueEntry entry in catalogue)
        if (entry.item.code.isNotEmpty) entry.item.code.toUpperCase(): entry,
    };
    final Map<String, CatalogueEntry> byName = <String, CatalogueEntry>{for (final CatalogueEntry entry in catalogue) entry.item.name.toUpperCase(): entry};
    final Map<String, int> seen = <String, int>{};
    final List<ItemImportError> errors = <ItemImportError>[];
    final List<ItemImportRow> planned = <ItemImportRow>[];
    for (int index = 1; index < rows.length; index++) {
      final List<String> cells = rows[index];
      if (cells.every((String cell) => cell.trim().isEmpty)) continue;
      String cell(String column) {
        final int? position = columns[column];
        return position == null || position >= cells.length ? '' : cells[position].trim();
      }

      try {
        final ItemImportRow row = _planRow(cell, index + 1, byCode, byName);
        final String key = row.isNew ? (row.item.code.isEmpty ? 'NAME:${row.item.name}' : 'CODE:${row.item.code}') : row.item.id;
        final int? earlier = seen[key];
        if (earlier != null) throw FormatException('SAME ITEM AS LINE $earlier');
        seen[key] = index + 1;
        planned.add(row);
      } on FormatException catch (error) {
        errors.add(ItemImportError(line: index + 1, message: error.message));
      } on UnsupportedError {
        errors.add(ItemImportError(line: index + 1, message: 'A NUMBER IN THIS LINE IS NOT VALID'));
      }
    }
    return ItemImportPlan(errors: errors, rows: planned);
  }

  static BackupFile _decodeBackup(Uint8List bytes) {
    final Object? json = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (json is! Map<String, dynamic>) throw const FormatException('Not a backup file');
    return BackupFile.fromJson(json);
  }

  static ItemImportPlan _headerProblem(String message) => ItemImportPlan(
    errors: <ItemImportError>[ItemImportError(line: 1, message: message)],
    rows: const <ItemImportRow>[],
  );

  ItemImportRow _planRow(String Function(String column) cell, int line, Map<String, CatalogueEntry> byCode, Map<String, CatalogueEntry> byName) {
    final String name = cell(columnName).toUpperCase();
    if (name.isEmpty) throw const FormatException('NO NAME');
    final int? retailCents = cell(columnRetail).asCentsOrNull;
    if (retailCents == null || retailCents <= 0) throw const FormatException('RETAIL PRICE IS MISSING OR NOT A NUMBER');
    final String code = cell(columnCode).toUpperCase();
    final CatalogueEntry? byNameMatch = byName[name];
    final CatalogueEntry? existing = code.isEmpty ? byNameMatch : byCode[code] ?? (byNameMatch != null && byNameMatch.item.code.isEmpty ? byNameMatch : null);
    final ItemUnit? base = existing?.item.baseUnit;
    final int wholesaleCents = _cents(cell(columnWholesale), 'WHOLESALE') ?? (base == null || base.wholesaleCents > retailCents ? retailCents : base.wholesaleCents);
    if (wholesaleCents > retailCents) throw const FormatException('WHOLESALE IS HIGHER THAN RETAIL');
    final int costCents = _cents(cell(columnCost), 'COST') ?? base?.costCents ?? 0;
    final int? stockMilli = _milli(cell(columnStock), 'STOCK');
    final int reorderMilli = _milli(cell(columnReorder), 'REORDER') ?? existing?.item.reorderMilli ?? 0;
    final bool isDecimal = _flag(cell(columnDecimal)) ?? existing?.item.isDecimal ?? false;
    final bool? tracksSerialsFlag = _flag(cell(columnTracksSerials));
    if (isDecimal && tracksSerialsFlag == true) throw const FormatException('A DECIMAL ITEM CANNOT TRACK SERIALS');
    final bool tracksSerials = !isDecimal && (tracksSerialsFlag ?? existing?.item.tracksSerials ?? false);
    final String unitName = cell(columnUnit).toUpperCase();
    final ItemUnit unit = ItemUnit(
      costCents: costCents,
      factor: 1,
      minCents: base == null || base.minCents > wholesaleCents ? 0 : base.minCents,
      retailCents: retailCents,
      wholesaleCents: wholesaleCents,
      name: unitName.isNotEmpty ? unitName : base?.name ?? defaultUnit,
    );
    final Item item = Item(
      isArchived: existing?.item.isArchived ?? false,
      isDecimal: isDecimal,
      isVatExempt: _flag(cell(columnVatExempt)) ?? existing?.item.isVatExempt ?? false,
      tracksSerials: tracksSerials,
      reorderMilli: reorderMilli,
      code: code.isNotEmpty ? code : existing?.item.code ?? '',
      groupId: existing?.item.groupId ?? '',
      id: existing?.item.id ?? _items.newId(),
      name: name,
      units: <ItemUnit>[unit, ...?existing?.item.packUnits],
    );
    return ItemImportRow(isNew: existing == null, line: line, stockChangeMilli: stockMilli == null ? 0 : stockMilli - (existing?.stockMilli ?? 0), item: item);
  }

  int? _cents(String text, String label) {
    if (text.isEmpty) return null;
    final int? cents = text.asCentsOrNull;
    if (cents == null || cents < 0) throw FormatException('$label IS NOT A NUMBER');
    return cents;
  }

  int? _milli(String text, String label) {
    if (text.isEmpty) return null;
    return text.asMilliOrNull ?? (throw FormatException('$label IS NOT A NUMBER'));
  }

  bool? _flag(String text) => text.isEmpty ? null : _yes.contains(text.toUpperCase());

  void _refreshAll() {
    refreshLedgers(ref);
    ref.invalidate(heldBillsControllerProvider);
    ref.invalidate(rangeActivityProvider);
    ref.invalidate(rangeReportProvider);
    ref.invalidate(repairsControllerProvider);
    ref.invalidate(settingsControllerProvider);
    ref.invalidate(staffControllerProvider);
    ref.invalidate(suppliersControllerProvider);
  }

  @override
  bool build() => false;
}
