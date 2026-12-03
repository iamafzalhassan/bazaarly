import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item.dart';
import '../../../models/price_tier.dart';
import '../../../models/shop_profile.dart';
import '../../../models/tax_mode.dart';
import '../widgets/bulk_price_sheet.dart';
import '../widgets/item_editor.dart';
import '../widgets/item_tag.dart';
import '../widgets/item_tile.dart';
import '../widgets/label_sheet.dart';
import 'item_filter.dart';
import 'item_row.dart';
import 'stock_take_screen.dart';

class ItemsScreen extends ConsumerStatefulWidget {
  const ItemsScreen({super.key});

  @override
  ConsumerState<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends ConsumerState<ItemsScreen> {
  final TextEditingController _searchController = TextEditingController();

  Map<String, Item> _itemsByCode = <String, Item>{};

  ItemFilter _filter = ItemFilter.active;

  String? _draftId;
  String? _selectedId;

  List<CatalogueEntry>? _indexedEntries;

  Item? _template;

  void _startNew() => setState(() {
    _template = null;
    _draftId = ref.read(itemsControllerProvider.notifier).newId();
    _selectedId = null;
  });

  void _select(String id) => setState(() {
    _draftId = null;
    _selectedId = id;
  });

  void _close() => setState(() {
    _draftId = null;
    _selectedId = null;
  });

  Future<void> _share(List<CatalogueEntry> visible) async {
    final bool isOpened = _filter == ItemFilter.lowStock
        ? await ref.read(itemsControllerProvider.notifier).shareReorderList(visible)
        : await ref.read(itemsControllerProvider.notifier).sharePriceList(visible.map((CatalogueEntry entry) => entry.item).toList(), isWholesale: ref.read(counterControllerProvider).tier == PriceTier.wholesale);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Future<void> _changePrices(List<Item> items) => showModalBottomSheet<void>(
    builder: (BuildContext context) => BulkPriceSheet(itemCount: items.length, onApply: (int basisPoints) => _applyPrices(items, basisPoints)),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _applyPrices(List<Item> items, int basisPoints) async {
    try {
      await ref.read(itemsControllerProvider.notifier).changePrices(items, basisPoints);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The prices could not be changed. Try again.');
      return false;
    }
    if (mounted) context.showSuccessSnackBar('Prices changed for ${items.length} items');
    return true;
  }

  Future<void> _save(Item item, int openingStockMilli) async {
    try {
      await ref.read(itemsControllerProvider.notifier).save(item, openingStockMilli: openingStockMilli);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('${item.name} could not be saved. Try again.');
      return;
    }
    if (!mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    context.showSuccessSnackBar('${item.name} saved');
    _select(item.id);
  }

  Widget _listPane(List<CatalogueEntry> entries) => SizedBox(
    width: AppSpacing.listPaneWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(
          subtitle: '${entries.where(ItemFilter.active.accepts).length} IN USE  ·  ${entries.where(ItemFilter.lowStock.accepts).length} RUNNING LOW',
          title: 'Items',
          trailing: SizedBox(
            width: AppSpacing.actionButtonWidth,
            child: FilledButton.icon(
              icon: const Icon(Icons.add, size: AppSpacing.iconButton),
              label: const Text('New Item', maxLines: 1),
              onPressed: _startNew,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
          child: AppTextField(
            controller: _searchController,
            inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
            label: 'Search by Name or Code',
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
          child: SegmentedChoice<ItemFilter>(labelOf: (ItemFilter filter) => filter.label, onSelected: (ItemFilter filter) => setState(() => _filter = filter), options: ItemFilter.values, selected: _filter),
        ),
        Expanded(
          child: ValueListenableBuilder<TextEditingValue>(builder: (BuildContext context, TextEditingValue search, Widget? child) => _results(entries, search.text), valueListenable: _searchController),
        ),
      ],
    ),
  );

  Widget _results(List<CatalogueEntry> entries, String query) {
    final List<CatalogueEntry> visible = entries.where((CatalogueEntry entry) => _filter.accepts(entry) && entry.item.matches(query)).toList();
    if (visible.isEmpty) {
      return EmptyState(
        icon: entries.isEmpty ? Icons.inventory_2_outlined : Icons.search_off_outlined,
        message: entries.isEmpty ? 'Add the things you sell, with their units and prices.' : 'Nothing matches that search.',
        title: entries.isEmpty ? 'No items yet' : 'No matching items',
      );
    }
    final List<ItemRow> rows = ItemRow.build(visible);
    return ListView.separated(
      itemBuilder: (BuildContext context, int index) => index == 0 ? _listActions(visible) : _row(rows[index - 1]),
      itemCount: rows.length + 1,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
      separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
    );
  }

  Widget _listActions(List<CatalogueEntry> visible) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: TextButton.icon(
              icon: const Icon(Icons.percent, size: AppSpacing.iconButton),
              label: Text('Prices of These ${visible.length}', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => unawaited(_changePrices(visible.map((CatalogueEntry entry) => entry.item).toList())),
            ),
          ),
          Expanded(
            child: TextButton.icon(
              icon: const Icon(Icons.share_outlined, size: AppSpacing.iconButton),
              label: Text(_filter == ItemFilter.lowStock ? 'Share Order List' : 'Share Price List', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => unawaited(_share(visible)),
            ),
          ),
        ],
      ),
      Row(
        children: <Widget>[
          Expanded(
            child: TextButton.icon(
              icon: const Icon(Icons.qr_code_2_outlined, size: AppSpacing.iconButton),
              label: Text('Labels for These ${visible.length}', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => unawaited(_printLabels(visible.map((CatalogueEntry entry) => entry.item).toList())),
            ),
          ),
          Expanded(
            child: TextButton.icon(
              icon: const Icon(Icons.fact_check_outlined, size: AppSpacing.iconButton),
              label: Text('Count These ${visible.where((CatalogueEntry entry) => !entry.item.isArchived).length}', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: visible.any((CatalogueEntry entry) => !entry.item.isArchived) ? () => unawaited(_stockTake(visible)) : null,
            ),
          ),
        ],
      ),
    ],
  );

  Future<void> _stockTake(List<CatalogueEntry> visible) =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => StockTakeScreen(itemIds: visible.where((CatalogueEntry entry) => !entry.item.isArchived).map((CatalogueEntry entry) => entry.item.id).toList())));

  Future<void> _printLabels(List<Item> items) => showModalBottomSheet<void>(
    builder: (BuildContext context) => LabelSheet(items: items),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Widget _row(ItemRow row) {
    final CatalogueEntry? entry = row.entry;
    if (entry == null) return _groupHeader(row);
    final Widget tile = ItemTile(entry: entry, isSelected: entry.item.id == _selectedId, onTap: () => _select(entry.item.id));
    return row.isVariant
        ? Padding(
            padding: const EdgeInsets.only(left: AppSpacing.lg),
            child: tile,
          )
        : tile;
  }

  Widget _groupHeader(ItemRow row) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Row(
      children: <Widget>[
        const Icon(Icons.layers_outlined, color: AppColors.textSecondary, size: AppSpacing.iconInline),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        ),
        const SizedBox(width: AppSpacing.sm),
        ItemTag(label: '${row.variantCount} VARIANTS'),
      ],
    ),
  );

  Widget _editorPane(List<CatalogueEntry> entries) {
    final ShopProfile profile = ref.watch(settingsControllerProvider);
    final bool isVatRegistered = profile.taxMode == TaxMode.vat;
    final String? draftId = _draftId;
    if (draftId != null) {
      return ItemEditor(
        key: ValueKey<String>('new-$draftId'),
        allowsDecimal: profile.allowsDecimalQuantity,
        isVatRegistered: isVatRegistered,
        itemId: draftId,
        itemsByCode: _codeIndex(entries),
        onCancel: _close,
        onSave: _save,
        template: _template,
      );
    }
    final CatalogueEntry? selected = entries.where((CatalogueEntry entry) => entry.item.id == _selectedId).firstOrNull;
    if (selected == null) return const EmptyState(icon: Icons.touch_app_outlined, message: 'Pick an item on the left to change its prices, or add a new one.', title: 'No item selected');
    return ItemEditor(
      key: ValueKey<String>(selected.item.id),
      allowsDecimal: profile.allowsDecimalQuantity,
      entry: selected,
      isVatRegistered: isVatRegistered,
      itemId: selected.item.id,
      itemsByCode: _codeIndex(entries),
      onCancel: _close,
      onMakeVariant: () => unawaited(_startVariant(selected.item)),
      onSave: _save,
      variantCount: CatalogueEntry.variantsOf(entries, selected.item).length,
    );
  }

  Map<String, Item> _codeIndex(List<CatalogueEntry> entries) {
    if (identical(entries, _indexedEntries)) return _itemsByCode;
    _indexedEntries = entries;
    return _itemsByCode = <String, Item>{
      for (final CatalogueEntry entry in entries)
        if (entry.item.code.isNotEmpty) entry.item.code: entry.item,
    };
  }

  Future<void> _startVariant(Item item) async {
    final String groupId;
    try {
      groupId = await ref.read(itemsControllerProvider.notifier).groupFor(item);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('${item.name} could not be grouped. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() {
      _draftId = ref.read(itemsControllerProvider.notifier).newId();
      _selectedId = null;
      _template = Item(isDecimal: item.isDecimal, isVatExempt: item.isVatExempt, tracksSerials: item.tracksSerials, reorderMilli: item.reorderMilli, code: '', groupId: groupId, id: '', name: '${item.name} ', units: item.units);
    });
  }

  Widget _layout(List<CatalogueEntry> entries) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _listPane(entries),
      const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
      Expanded(child: _editorPane(entries)),
    ],
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(itemsControllerProvider)
      .when(
        data: _layout,
        error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'The item list could not be read from this tablet.', title: 'Something went wrong'),
        loading: () => const Center(child: AppLoader()),
      );
}
