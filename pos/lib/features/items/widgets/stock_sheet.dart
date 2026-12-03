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
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item_unit.dart';
import '../../../models/stock_location.dart';
import '../../../models/stock_reason.dart';
import '../../../models/supplier.dart';
import '../../../models/trade_pack.dart';
import '../../suppliers/widgets/supplier_picker_sheet.dart';

enum StockAction {
  receive,
  count,
  transfer;

  String get title => switch (this) {
    StockAction.receive => 'Receive Stock',
    StockAction.count => 'Correct the Stock Count',
    StockAction.transfer => 'Move Between Shop and Godown',
  };
}

class StockSheet extends ConsumerStatefulWidget {
  const StockSheet({super.key, required this.entry, required this.action});

  final CatalogueEntry entry;

  final StockAction action;

  @override
  ConsumerState<StockSheet> createState() => _StockSheetState();
}

class _StockSheetState extends ConsumerState<StockSheet> {
  static final DateFormat _expiryFormat = DateFormat('dd MMM yyyy');

  final TextEditingController _batchController = TextEditingController();
  final TextEditingController _costController = TextEditingController();
  final TextEditingController _extrasController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController();

  bool _isConsignment = false;
  bool _isSaving = false;

  late ItemUnit _unit = widget.entry.item.baseUnit;

  StockLocation _location = StockLocation.shop;

  DateTime? _expiry;

  Supplier? _supplier;

  bool get _isMissingCost => widget.action == StockAction.receive && _isConsignment && (_costController.text.asCentsOrNull ?? 0) <= 0;
  bool get _isOverTransfer => widget.action == StockAction.transfer && _movementMilli > _available(_location);

  bool get _isValid => switch (widget.action) {
    StockAction.count => _qtyController.text.trim().isNotEmpty && _movementMilli != 0,
    StockAction.receive => _enteredMilli > 0 && !_isMissingCost,
    StockAction.transfer => _enteredMilli > 0 && !_isOverTransfer,
  };

  int get _enteredMilli => _qtyController.text.asMilliOrNull ?? 0;
  int get _movementMilli => widget.action == StockAction.count ? _enteredMilli * _unit.factor - _available(_location) : _enteredMilli * _unit.factor;

  String get _baseName => widget.entry.item.baseUnit.name;

  String get _hint {
    if (_isMissingCost) return 'Enter the cost, so the supplier is owed the right amount as it sells';
    if (_isOverTransfer) return 'Only ${_available(_location).asQuantity} $_baseName in the ${_location.label.toLowerCase()}';
    if (_movementMilli == 0) return 'No change to stock';
    if (widget.action == StockAction.transfer) return 'Moves ${_movementMilli.asQuantity} $_baseName to the ${_otherLocation.label.toLowerCase()}';
    return '${_movementMilli > 0 ? 'Adds' : 'Removes'} ${_movementMilli.abs().asQuantity} $_baseName';
  }

  String get _locationLabel => widget.action == StockAction.transfer ? 'Move From' : 'Where';

  StockLocation get _otherLocation => _location == StockLocation.shop ? StockLocation.godown : StockLocation.shop;

  int _available(StockLocation location) => location == StockLocation.godown ? widget.entry.godownMilli : widget.entry.stockMilli;

  void _refresh(String _) => setState(() {});

  Future<void> _pickExpiry() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(context: context, firstDate: now, initialDate: _expiry ?? DateTime(now.year + 1, now.month, now.day), lastDate: DateTime(now.year + 10));
    if (picked != null && mounted) setState(() => _expiry = picked);
  }

  Future<void> _pickSupplier() => showModalBottomSheet<void>(
    builder: (BuildContext context) => SupplierPickerSheet(onSelected: _setSupplier, selectedId: _supplier?.id),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  void _setSupplier(Supplier? supplier) => setState(() {
    _isConsignment = supplier != null && _isConsignment;
    _supplier = supplier;
  });

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    try {
      await switch (widget.action) {
        StockAction.receive =>
          ref
              .read(suppliersControllerProvider.notifier)
              .receive(
                batch: _batchController.text.trim().toUpperCase(),
                expiry: _expiry,
                extrasCents: _extrasController.text.asCentsOrNull ?? 0,
                isConsignment: _isConsignment,
                item: widget.entry.item,
                location: _location,
                qtyMilli: _enteredMilli,
                supplier: _supplier,
                unit: _unit,
                unitCostCents: _costController.text.asCentsOrNull ?? 0,
              ),
        StockAction.count => ref.read(itemsControllerProvider.notifier).moveStock(widget.entry.item.id, _movementMilli, StockReason.adjustment, location: _location),
        StockAction.transfer => ref.read(itemsControllerProvider.notifier).transfer(widget.entry.item.id, _movementMilli, from: _location, to: _otherLocation),
      };
    } catch (_) {
      if (!mounted) return;
      context.showErrorSnackBar('The stock change could not be saved. Try again.');
      setState(() => _isSaving = false);
      return;
    }
    if (!mounted) return;
    context.showSuccessSnackBar('Stock updated');
    Navigator.of(context).pop();
  }

  Widget _money(TextEditingController controller, String label) => AppTextField(
    controller: controller,
    inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    label: label,
    onChanged: _refresh,
    prefixText: 'Rs. ',
    selectAllOnFocus: true,
    textInputAction: TextInputAction.next,
  );

  @override
  void dispose() {
    _batchController.dispose();
    _costController.dispose();
    _extrasController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? expiry = _expiry;
    final Supplier? supplier = _supplier;
    return SingleChildScrollView(
      child: SheetFrame(
        title: widget.action.title,
        children: <Widget>[
          Text(
            '${widget.entry.item.name}: ${widget.entry.stockMilli.asQuantity} $_baseName in the shop, ${widget.entry.godownMilli.asQuantity} in the godown',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.listSecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(_locationLabel.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
          const SizedBox(height: AppSpacing.sm),
          SegmentedChoice<StockLocation>(labelOf: (StockLocation location) => location.label, onSelected: (StockLocation location) => setState(() => _location = location), options: StockLocation.values, selected: _location),
          const SizedBox(height: AppSpacing.md),
          if (widget.entry.item.units.length > 1) SegmentedChoice<ItemUnit>(labelOf: (ItemUnit unit) => unit.name, onSelected: (ItemUnit unit) => setState(() => _unit = unit), options: widget.entry.item.units, selected: _unit),
          if (widget.entry.item.units.length > 1) const SizedBox(height: AppSpacing.md),
          AppTextField(
            autofocus: true,
            controller: _qtyController,
            inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: widget.entry.item.isDecimal ? 3 : 0)],
            keyboardType: TextInputType.numberWithOptions(decimal: widget.entry.item.isDecimal),
            label: switch (widget.action) {
              StockAction.receive => 'Received in ${_unit.name}',
              StockAction.count => 'Counted in the ${_location.label} in ${_unit.name}',
              StockAction.transfer => 'How Many ${_unit.name} to Move',
            },
            onChanged: _refresh,
            selectAllOnFocus: true,
            textInputAction: TextInputAction.next,
          ),
          if (widget.action == StockAction.receive) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(child: _money(_costController, 'Cost per ${_unit.name} (Optional)')),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _money(_extrasController, 'Freight and Duty (Optional)')),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              icon: const Icon(Icons.local_shipping_outlined, size: AppSpacing.iconButton),
              label: Text(supplier == null ? 'Choose Supplier (Optional)' : 'FROM ${supplier.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => unawaited(_pickSupplier()),
            ),
            if (supplier != null) const SizedBox(height: AppSpacing.md),
            if (supplier != null)
              SegmentedChoice<bool>(
                labelOf: (bool isConsignment) => isConsignment ? 'On Consignment, Pay When Sold' : 'Bought, I Owe Now',
                onSelected: (bool value) => setState(() => _isConsignment = value),
                options: const <bool>[false, true],
                selected: _isConsignment,
              ),
            if (ref.watch(settingsControllerProvider).hasPack(TradePack.expiryBatch)) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      controller: _batchController,
                      inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                      label: 'Batch Number',
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.done,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event_outlined, size: AppSpacing.iconButton),
                      label: Text(expiry == null ? 'Expiry Date' : 'EXPIRES ${_expiryFormat.format(expiry).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      onPressed: () => unawaited(_pickExpiry()),
                    ),
                  ),
                ],
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(_hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: _isOverTransfer || _isMissingCost ? AppTextStyles.errorHint : AppTextStyles.listSecondary),
          const SizedBox(height: AppSpacing.lg),
          SheetActions(
            primary: FilledButton(
              onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
              child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save', maxLines: 1),
            ),
            secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
          ),
        ],
      ),
    );
  }
}
