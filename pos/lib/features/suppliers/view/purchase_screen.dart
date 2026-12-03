import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item.dart';
import '../../../models/item_unit.dart';
import '../../../models/purchase.dart';
import '../../../models/purchase_line.dart';
import '../../../models/purchase_order.dart';
import '../../../models/stock_location.dart';
import '../../../models/supplier.dart';
import '../../../models/trade_pack.dart';
import '../providers/purchasing_providers.dart';
import 'purchase_mode.dart';

class PurchaseScreen extends ConsumerStatefulWidget {
  const PurchaseScreen({super.key, this.mode = PurchaseMode.invoice, this.order, required this.supplier});

  final PurchaseMode mode;

  final PurchaseOrder? order;

  final Supplier supplier;

  @override
  ConsumerState<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends ConsumerState<PurchaseScreen> {
  static final DateFormat _expiryFormat = DateFormat('dd MMM yy');

  final List<_DraftLine> _lines = <_DraftLine>[];

  final TextEditingController _discountController = TextEditingController();
  final TextEditingController _freightController = TextEditingController();
  final TextEditingController _invoiceController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _vatController = TextEditingController();

  bool _isConsignment = false;
  bool _isSaving = false;

  int _nextLineId = 0;

  String _filteredQuery = '';

  List<CatalogueEntry> _filteredEntries = <CatalogueEntry>[];

  StockLocation _location = StockLocation.shop;

  int? _focusLineId;

  List<CatalogueEntry>? _filteredSource;

  bool get _hasExtras => widget.mode.isInvoice && !_isConsignment;
  bool get _isValid {
    final List<Purchase>? purchases = ref.read(supplierPurchasesProvider(widget.supplier.id)).valueOrNull;
    if (_lines.isEmpty || (widget.mode.isInvoice && purchases == null) || _isDuplicateIn(purchases ?? <Purchase>[])) return false;
    if (_hasExtras && _totalCents <= 0) return false;
    return _lines.every((_DraftLine line) => line.isValidFor(widget.mode) && _shortOf(line) <= 0);
  }

  int get _discountCents => _hasExtras ? _discountController.text.asCentsOrNull ?? 0 : 0;
  int get _freightCents => _hasExtras ? _freightController.text.asCentsOrNull ?? 0 : 0;
  int get _linesCents => _lines.fold(0, (int sum, _DraftLine line) => sum + line.totalCents);
  int get _totalCents => _linesCents - _discountCents + _freightCents + _vatCents;
  int get _vatCents => _hasExtras ? _vatController.text.asCentsOrNull ?? 0 : 0;

  bool _isDuplicateIn(List<Purchase> purchases) {
    if (!widget.mode.isInvoice) return false;
    final String invoiceNo = _invoiceController.text.trim().toUpperCase();
    return invoiceNo.isNotEmpty && purchases.any((Purchase purchase) => !purchase.isDebitNote && purchase.invoiceNo == invoiceNo);
  }

  int _defaultCost(String itemId, ItemUnit unit) {
    if (widget.mode != PurchaseMode.debitNote) return unit.costCents;
    return ref.read(supplierLastCostsProvider(widget.supplier.id)).valueOrNull?[PurchaseLine.costKey(itemId, unit.name)] ?? unit.costCents;
  }

  int _shortOf(_DraftLine line) {
    if (widget.mode != PurchaseMode.debitNote) return 0;
    final CatalogueEntry? entry = (ref.read(itemsControllerProvider).valueOrNull ?? <CatalogueEntry>[]).where((CatalogueEntry candidate) => candidate.item.id == line.item.id).firstOrNull;
    final int available = entry == null ? 0 : (_location == StockLocation.godown ? entry.godownMilli : entry.stockMilli);
    return line.qtyMilli * line.unit.factor - available;
  }

  void _refresh(String _) => setState(() {});

  void _add(CatalogueEntry entry, {ItemUnit? unit, int qtyMilli = 0, int costCents = 0}) => setState(() {
    final ItemUnit chosen = unit ?? entry.item.baseUnit;
    final int cost = costCents > 0 ? costCents : _defaultCost(entry.item.id, chosen);
    final int lineId = _nextLineId;
    _focusLineId = lineId;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (_focusLineId == lineId) _focusLineId = null;
    });
    _lines.add(
      _DraftLine(
        id: _nextLineId++,
        batchController: TextEditingController(),
        costController: TextEditingController(text: cost > 0 ? cost.asAmount : ''),
        qtyController: TextEditingController(text: qtyMilli > 0 ? qtyMilli.asQuantity : ''),
        item: entry.item,
        unit: chosen,
      ),
    );
  });

  void _addRunningLow(List<CatalogueEntry> entries) {
    final Set<String> added = _lines.map((_DraftLine line) => line.item.id).toSet();
    final List<CatalogueEntry> low = entries.where((CatalogueEntry entry) => !entry.item.isArchived && entry.item.reorderMilli > 0 && (entry.isLow || entry.isOut) && !added.contains(entry.item.id)).toList();
    if (low.isEmpty) {
      context.showBriefSnackBar('Nothing is running low. Set reorder levels in Items to use this.');
      return;
    }
    for (final CatalogueEntry entry in low) {
      final int suggested = entry.item.reorderMilli * 2 - entry.stockMilli;
      _add(entry, qtyMilli: suggested < entry.item.reorderMilli ? entry.item.reorderMilli : suggested);
    }
    setState(() => _focusLineId = null);
  }

  void _remove(_DraftLine line) {
    setState(() => _lines.remove(line));
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => line.dispose());
  }

  void _setUnit(_DraftLine line, ItemUnit unit) => setState(() {
    line.unit = unit;
    final int cost = _defaultCost(line.item.id, unit);
    line.costController.text = cost > 0 ? cost.asAmount : '';
  });

  Future<void> _prefillFromOrder(PurchaseOrder order) async {
    final List<CatalogueEntry> entries = await ref.read(itemsControllerProvider.future);
    if (!mounted) return;
    int missing = 0;
    for (final PurchaseLine line in order.lines) {
      final CatalogueEntry? entry = entries.where((CatalogueEntry candidate) => candidate.item.id == line.itemId).firstOrNull;
      if (entry == null) {
        missing++;
        continue;
      }
      final ItemUnit? unit = entry.item.units.where((ItemUnit candidate) => candidate.name == line.unitName).firstOrNull;
      final int factor = line.factor < 1 ? 1 : line.factor;
      unit == null ? _add(entry, costCents: (line.unitCostCents + factor ~/ 2) ~/ factor, qtyMilli: line.qtyMilli * factor) : _add(entry, costCents: line.unitCostCents, qtyMilli: line.qtyMilli, unit: unit);
    }
    setState(() => _focusLineId = null);
    if (missing > 0 && mounted) context.showErrorSnackBar('$missing ${missing == 1 ? 'line is' : 'lines are'} left out because the item no longer exists.');
  }

  Future<void> _pickExpiry(_DraftLine line) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(context: context, firstDate: now, initialDate: line.expiry ?? DateTime(now.year + 1, now.month, now.day), lastDate: DateTime(now.year + 10));
    if (picked != null && mounted) setState(() => line.expiry = picked);
  }

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    final String reference = _invoiceController.text.trim().toUpperCase();
    final List<PurchaseLine> lines = _lines.map((_DraftLine line) => line.toLine()).toList();
    final String message;
    try {
      message = await _persist(reference, lines);
    } catch (_) {
      if (!mounted) return;
      context.showErrorSnackBar('The ${widget.mode.isOrder ? 'order' : (widget.mode.isInvoice ? 'invoice' : 'debit note')} could not be saved. Try again.');
      setState(() => _isSaving = false);
      return;
    }
    unawaited(HapticFeedback.mediumImpact());
    if (!mounted) return;
    context.showSuccessSnackBar(message);
    Navigator.of(context).pop();
  }

  Future<String> _persist(String reference, List<PurchaseLine> lines) async {
    final String name = widget.supplier.name;
    switch (widget.mode) {
      case PurchaseMode.invoice:
        await ref
            .read(suppliersControllerProvider.notifier)
            .receiveInvoice(
              widget.supplier,
              discountCents: _discountCents,
              freightCents: _freightCents,
              invoiceNo: reference,
              isConsignment: _isConsignment,
              lines: lines,
              location: _location,
              orderId: widget.order?.id,
              vatCents: _vatCents,
            );
        return _isConsignment ? 'Consignment stock received from $name' : '${_totalCents.asLkr} added to what you owe $name';
      case PurchaseMode.debitNote:
        await ref.read(suppliersControllerProvider.notifier).sendBack(widget.supplier, lines: lines, location: _location, referenceNo: reference);
        return '${_linesCents.asLkr} taken off what you owe $name';
      case PurchaseMode.order:
        final PurchaseOrder order = await ref.read(suppliersControllerProvider.notifier).createOrder(widget.supplier, lines: lines, note: reference);
        return '${order.number} saved for $name. Send it from the supplier page.';
    }
  }

  Widget _money(_DraftLine line) => AppTextField(
    controller: line.costController,
    inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    label: '${widget.mode.costLabel} ${line.unit.name}',
    onChanged: _refresh,
    prefixText: 'Rs. ',
    selectAllOnFocus: true,
    textInputAction: TextInputAction.next,
  );

  Widget _lineCard(_DraftLine line, int index, bool tracksExpiry) => Container(
    key: ValueKey<int>(line.id),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.divider),
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      color: AppColors.surfaceCard,
    ),
    padding: const EdgeInsets.all(AppSpacing.cardPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            SizedBox(
              width: AppSpacing.indexColumn,
              child: Text('${index + 1}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ),
            Expanded(
              child: Text(line.item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: AppSpacing.amountColumn,
              child: Text(line.totalCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: AppSpacing.iconButton),
              onPressed: _isSaving ? null : () => _remove(line),
              tooltip: 'Remove ${line.item.name}',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            if (line.item.units.length > 1) ...<Widget>[
              Expanded(
                child: SegmentedChoice<ItemUnit>(labelOf: (ItemUnit unit) => unit.name, onSelected: (ItemUnit unit) => _setUnit(line, unit), options: line.item.units, selected: line.unit),
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: AppTextField(
                autofocus: line.id == _focusLineId,
                controller: line.qtyController,
                inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: line.item.isDecimal ? 3 : 0)],
                keyboardType: TextInputType.numberWithOptions(decimal: line.item.isDecimal),
                label: '${widget.mode.qtyLabel} ${line.unit.name}',
                onChanged: _refresh,
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _money(line)),
          ],
        ),
        if (tracksExpiry && widget.mode.isInvoice) ...<Widget>[const SizedBox(height: AppSpacing.sm), _batchRow(line)],
        if (_shortOf(line) > 0) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Only ${(line.qtyMilli * line.unit.factor - _shortOf(line)).asQuantity} ${line.item.baseUnit.name} in the ${_location.label.toLowerCase()}. You cannot send back more than you have.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.errorHint,
          ),
        ],
      ],
    ),
  );

  Widget _batchRow(_DraftLine line) {
    final DateTime? expiry = line.expiry;
    return Row(
      children: <Widget>[
        Expanded(
          child: AppTextField(
            controller: line.batchController,
            inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
            label: 'Batch No (Optional)',
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.event_outlined, size: AppSpacing.iconButton),
            label: Text(expiry == null ? 'NO EXPIRY' : 'EXP ${_expiryFormat.format(expiry).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: _isSaving ? null : () => unawaited(_pickExpiry(line)),
          ),
        ),
        if (expiry != null)
          IconButton(
            icon: const Icon(Icons.close, size: AppSpacing.iconButton),
            onPressed: _isSaving ? null : () => setState(() => line.expiry = null),
            tooltip: 'Clear Expiry',
          ),
      ],
    );
  }

  Widget _extraField(TextEditingController controller, String label) => AppTextField(
    controller: controller,
    inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    label: label,
    onChanged: _refresh,
    prefixText: 'Rs. ',
    selectAllOnFocus: true,
    textInputAction: TextInputAction.next,
  );

  Widget _extrasRow() => Row(
    children: <Widget>[
      Expanded(child: _extraField(_discountController, 'Invoice Discount')),
      const SizedBox(width: AppSpacing.md),
      Expanded(child: _extraField(_vatController, 'VAT on Invoice')),
      const SizedBox(width: AppSpacing.md),
      Expanded(child: _extraField(_freightController, 'Freight and Transport')),
    ],
  );

  String _footerLabel() => switch (widget.mode) {
    PurchaseMode.invoice when _isConsignment => '${_lines.length} LINES  ·  OWED ONLY AS THE GOODS SELL',
    PurchaseMode.invoice => '${_lines.length} LINES  ·  ADDS TO WHAT YOU OWE  ·  DISCOUNT AND FREIGHT SPREAD INTO ITEM COSTS',
    PurchaseMode.debitNote => '${_lines.length} LINES  ·  TAKEN OFF WHAT YOU OWE AND OUT OF STOCK',
    PurchaseMode.order => '${_lines.length} LINES  ·  NOTHING CHANGES UNTIL THE GOODS ARRIVE',
  };

  Widget _invoicePane(List<Purchase> purchases, bool tracksExpiry) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(subtitle: '${widget.mode.isOrder ? 'TO' : (widget.mode.isInvoice ? 'FROM' : 'BACK TO')} ${widget.supplier.name}${widget.order == null ? '' : '  ·  ${widget.order!.number}'}', title: widget.mode.title),
      if (_isDuplicateIn(purchases))
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, 0),
          child: Text('Invoice ${_invoiceController.text.trim().toUpperCase()} from ${widget.supplier.name} is already entered.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                controller: _invoiceController,
                inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                label: widget.mode.numberLabel,
                onChanged: _refresh,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
              ),
            ),
            if (!widget.mode.isOrder) ...<Widget>[
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: SegmentedChoice<StockLocation>(
                  labelOf: (StockLocation location) => '${widget.mode.isInvoice ? 'TO' : 'FROM'} ${location.label.toUpperCase()}',
                  onSelected: (StockLocation location) => setState(() => _location = location),
                  options: StockLocation.values,
                  selected: _location,
                ),
              ),
            ],
          ],
        ),
      ),
      if (widget.mode.isInvoice)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
          child: SegmentedChoice<bool>(
            labelOf: (bool isConsignment) => isConsignment ? 'On Consignment, Pay When Sold' : 'Bought, I Owe Now',
            onSelected: (bool value) => setState(() => _isConsignment = value),
            options: const <bool>[false, true],
            selected: _isConsignment,
          ),
        ),
      if (widget.mode == PurchaseMode.debitNote)
        const Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
          child: Text('For goods you bought. Unsold consignment stock goes back with Return Consignment instead.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
      Expanded(
        child: _lines.isEmpty
            ? EmptyState(icon: Icons.inventory_2_outlined, message: 'Tap items on the right to add them to this ${widget.mode.isOrder ? 'order' : 'list'}.', title: 'No lines yet')
            : ListView.separated(
                itemBuilder: (BuildContext context, int index) => index < _lines.length ? _lineCard(_lines[index], index, tracksExpiry) : _extrasRow(),
                itemCount: _lines.length + (_hasExtras ? 1 : 0),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
                separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
              ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_hasExtras && _lines.isNotEmpty && _totalCents <= 0) ...<Widget>[
              const Text('The discount is bigger than the invoice. Check the amounts.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
              const SizedBox(height: AppSpacing.sm),
            ],
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(_footerLabel(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(_totalCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.totalsValueBold),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SheetActions(
              primary: FilledButton(
                onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
                child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text(widget.mode.saveLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              secondary: OutlinedButton(
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _catalogueList(List<CatalogueEntry> entries) {
    final List<CatalogueEntry> visible = _visibleCatalogue(entries);
    if (visible.isEmpty) {
      return EmptyState(icon: Icons.search_off_outlined, message: entries.isEmpty ? 'Add items on the Items screen first.' : 'Nothing matches that search.', title: entries.isEmpty ? 'No items yet' : 'No matching items');
    }
    return ListView.separated(
      itemBuilder: (BuildContext context, int index) => _catalogueTile(visible[index]),
      itemCount: visible.length,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
      separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
    );
  }

  List<CatalogueEntry> _visibleCatalogue(List<CatalogueEntry> entries) {
    final String query = _searchController.text;
    if (identical(entries, _filteredSource) && query == _filteredQuery) return _filteredEntries;
    _filteredSource = entries;
    _filteredQuery = query;
    return _filteredEntries = entries.where((CatalogueEntry entry) => !entry.item.isArchived && entry.item.matches(query)).toList();
  }

  Widget _catalogueTile(CatalogueEntry entry) {
    final Item item = entry.item;
    return TapCard(
      onTap: _isSaving ? () {} : () => _add(entry),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${item.code.isEmpty ? 'NO CODE' : item.code}  ·  ${entry.stockMilli.asQuantity} ${item.baseUnit.name} IN SHOP',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: entry.isLow || entry.isOut ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(Icons.add_circle_outline, color: AppColors.primary, size: AppSpacing.iconTile),
        ],
      ),
    );
  }

  Widget _cataloguePane() => SizedBox(
    width: AppSpacing.listPaneWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PaneHeader(subtitle: 'TAP AN ITEM TO ADD A LINE', title: 'Items'),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
          child: AppTextField(
            controller: _searchController,
            inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
            label: 'Search by Name or Code',
            onChanged: _refresh,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
          ),
        ),
        if (widget.mode.isOrder)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.playlist_add, size: AppSpacing.iconButton),
              label: const Text('Add Everything Running Low', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: _isSaving ? null : () => _addRunningLow(ref.read(itemsControllerProvider).valueOrNull ?? <CatalogueEntry>[]),
            ),
          ),
        Expanded(
          child: ref
              .watch(itemsControllerProvider)
              .when(
                data: _catalogueList,
                error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Items could not be read from this tablet.', title: 'Something went wrong'),
                loading: () => const Center(child: AppLoader()),
              ),
        ),
      ],
    ),
  );

  @override
  void initState() {
    super.initState();
    final PurchaseOrder? order = widget.order;
    if (order != null) WidgetsBinding.instance.addPostFrameCallback((Duration _) => unawaited(_prefillFromOrder(order)));
  }

  @override
  void dispose() {
    for (final _DraftLine line in _lines) {
      line.dispose();
    }
    _discountController.dispose();
    _freightController.dispose();
    _invoiceController.dispose();
    _searchController.dispose();
    _vatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == PurchaseMode.debitNote) ref.watch(supplierLastCostsProvider(widget.supplier.id));
    return PopScope(
      canPop: !_isSaving,
      child: Scaffold(
        body: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _invoicePane(ref.watch(supplierPurchasesProvider(widget.supplier.id)).valueOrNull ?? <Purchase>[], ref.watch(settingsControllerProvider).hasPack(TradePack.expiryBatch))),
              const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
              _cataloguePane(),
            ],
          ),
        ),
      ),
    );
  }
}

class _DraftLine {
  final int id;

  final TextEditingController batchController;
  final TextEditingController costController;
  final TextEditingController qtyController;

  final Item item;

  ItemUnit unit;

  DateTime? expiry;

  _DraftLine({required this.id, required this.batchController, required this.costController, required this.qtyController, required this.item, required this.unit});

  int get qtyMilli => qtyController.text.asMilliOrNull ?? 0;
  int get totalCents => (qtyMilli * unitCostCents + 500) ~/ 1000;
  int get unitCostCents => costController.text.asCentsOrNull ?? 0;

  void dispose() {
    batchController.dispose();
    costController.dispose();
    qtyController.dispose();
  }

  bool isValidFor(PurchaseMode mode) => qtyMilli > 0 && (!mode.needsCost || unitCostCents > 0);

  PurchaseLine toLine() => PurchaseLine(factor: unit.factor, qtyMilli: qtyMilli, unitCostCents: unitCostCents, batch: batchController.text.trim().toUpperCase(), itemId: item.id, itemName: item.name, unitName: unit.name, expiry: expiry);
}
