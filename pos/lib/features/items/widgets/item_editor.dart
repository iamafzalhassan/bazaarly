import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_theme.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item.dart';
import 'item_fields.dart';
import 'label_sheet.dart';
import 'stock_sheet.dart';
import 'unit_card.dart';

class ItemEditor extends StatefulWidget {
  const ItemEditor({
    super.key,
    required this.allowsDecimal,
    this.isVatRegistered = false,
    this.variantCount = 0,
    required this.itemId,
    this.itemsByCode = const <String, Item>{},
    this.entry,
    required this.onSave,
    this.template,
    required this.onCancel,
    this.onMakeVariant,
  });

  final bool allowsDecimal;
  final bool isVatRegistered;

  final int variantCount;

  final String itemId;

  final Map<String, Item> itemsByCode;

  final CatalogueEntry? entry;

  final Future<void> Function(Item item, int openingStockMilli) onSave;

  final Item? template;

  final VoidCallback onCancel;
  final VoidCallback? onMakeVariant;

  @override
  State<ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<ItemEditor> {
  late final ItemFields _fields = ItemFields(widget.entry?.item ?? widget.template);

  bool _isSaving = false;

  bool get _isNew => widget.entry == null;

  String? get _problem {
    final String? problem = _fields.problem;
    if (problem != null) return problem;
    final String code = _fields.codeController.text.trim().toUpperCase();
    final Item? owner = widget.itemsByCode[code];
    return code.isNotEmpty && owner != null && owner.id != widget.itemId ? 'Code $code is already on ${owner.name}' : null;
  }

  void _refresh(String _) => setState(() {});

  void _setDecimal(bool value) => setState(() => _fields.isDecimal = value);

  void _setVatExempt(bool value) => setState(() => _fields.isVatExempt = value);

  void _setTracksSerials(bool value) => setState(() => _fields.tracksSerials = value);

  void _addUnit() => setState(_fields.addUnit);

  void _removeUnit(UnitFields unit) {
    setState(() => _fields.removeUnit(unit));
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => unit.dispose());
  }

  Future<void> _save() async {
    if (_problem != null || _isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    await widget.onSave(_fields.toItem(widget.itemId), _isNew ? _fields.openingStockMilli : 0);
    if (mounted) setState(() => _isSaving = false);
  }

  Widget _constrained(Widget child) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      child: child,
    ),
  );

  Widget _detailsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'DETAILS'),
      Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: AppTextField(
              autofocus: _isNew,
              controller: _fields.nameController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Item Name',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppTextField(
              controller: _fields.codeController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Code or Barcode (Optional)',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
            ),
          ),
        ],
      ),
      if (widget.allowsDecimal) const SizedBox(height: AppSpacing.md),
      if (widget.allowsDecimal) _optionCard('Sold in Decimals', 'For kilos, metres and yards, so you can sell 1.5 or 0.25', Switch(onChanged: _setDecimal, value: _fields.isDecimal)),
      if (widget.isVatRegistered) const SizedBox(height: AppSpacing.md),
      if (widget.isVatRegistered) _optionCard('VAT Exempt', 'No VAT is added or shown for this item on bills', Switch(onChanged: _setVatExempt, value: _fields.isVatExempt)),
      if (!_fields.isDecimal) const SizedBox(height: AppSpacing.md),
      if (!_fields.isDecimal) _optionCard('Track Serial / IMEI', 'Each unit sold needs its serial or IMEI before the bill is charged', Switch(onChanged: _setTracksSerials, value: _fields.tracksSerials)),
      if (!_isNew && _fields.groupId.isNotEmpty) const SizedBox(height: AppSpacing.md),
      if (!_isNew && _fields.groupId.isNotEmpty)
        _optionCard(
          'Variant Group',
          widget.variantCount > 1 ? 'One of ${widget.variantCount} variants of the same item' : 'No other variants left in this group',
          TextButton(onPressed: _isSaving ? null : () => unawaited(_removeFromGroup()), child: const Text('Remove From Group', maxLines: 1)),
        ),
    ],
  );

  Widget _optionCard(String title, String subtitle, Widget trailing) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.divider),
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      color: AppColors.surfaceCard,
    ),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.cardPadding, vertical: AppSpacing.sm),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        trailing,
      ],
    ),
  );

  Future<void> _removeFromGroup() async {
    if (_isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    await widget.onSave(_fields.toItem(widget.itemId).copyWith(groupId: ''), 0);
    if (mounted) setState(() => _isSaving = false);
  }

  Widget _unitsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'UNITS AND PRICES'),
      for (int index = 0; index < _fields.units.length; index++) ...<Widget>[
        UnitCard(
          key: ObjectKey(_fields.units[index]),
          baseUnitName: _fields.baseUnitName,
          fields: _fields.units[index],
          label: index == 0 ? 'BASE UNIT' : 'PACK UNIT $index',
          onChanged: _refresh,
          onRemove: index == 0 ? null : () => _removeUnit(_fields.units[index]),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.add, size: AppSpacing.iconButton),
          label: const Text('Add Pack Unit', maxLines: 1),
          onPressed: _addUnit,
        ),
      ),
    ],
  );

  Widget _stockSection(String? problem) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'STOCK'),
      if (!_isNew) _stockActions(widget.entry!),
      if (!_isNew) const SizedBox(height: AppSpacing.md),
      Row(
        children: <Widget>[
          Expanded(
            child: _isNew
                ? _quantityField(_fields.openingController, 'Opening Stock in ${_fields.baseUnitName} (Optional)')
                : OutlinedButton(
                    onPressed: problem == null && !_isSaving ? () => unawaited(_toggleArchive()) : null,
                    style: _fields.isArchived ? null : AppTheme.dangerButton,
                    child: Text(_fields.isArchived ? 'Bring Back to Counter' : 'Archive Item', maxLines: 1),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: _quantityField(_fields.reorderController, 'Warn When Below (${_fields.baseUnitName})')),
        ],
      ),
    ],
  );

  Widget _quantityField(TextEditingController controller, String label) => AppTextField(
    controller: controller,
    inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: _fields.isDecimal ? 3 : 0)],
    keyboardType: TextInputType.numberWithOptions(decimal: _fields.isDecimal),
    label: label,
    onChanged: _refresh,
    selectAllOnFocus: true,
    textInputAction: TextInputAction.done,
  );

  Future<void> _toggleArchive() async {
    if (_isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    await widget.onSave(_fields.toItem(widget.itemId).copyWith(isArchived: !_fields.isArchived), 0);
    if (mounted) setState(() => _isSaving = false);
  }

  Widget _stockActions(CatalogueEntry entry) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(
        '${entry.stockMilli.asQuantity} ${entry.item.baseUnit.name} in the shop  ·  ${entry.godownMilli.asQuantity} in the godown',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.fieldValue.copyWith(color: entry.stockMilli > 0 ? AppColors.textPrimary : AppColors.danger),
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: <Widget>[
          for (final StockAction action in StockAction.values) ...<Widget>[
            if (action != StockAction.values.first) const SizedBox(width: AppSpacing.md),
            Expanded(
              child: OutlinedButton(
                onPressed: () => unawaited(_openStock(entry, action)),
                child: Text(switch (action) {
                  StockAction.receive => 'Receive',
                  StockAction.count => 'Correct Count',
                  StockAction.transfer => 'Move Stock',
                }, maxLines: 1),
              ),
            ),
          ],
        ],
      ),
    ],
  );

  Future<void> _openStock(CatalogueEntry entry, StockAction action) => showModalBottomSheet<void>(
    builder: (BuildContext context) => StockSheet(action: action, entry: entry),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _openLabels(Item item) => showModalBottomSheet<void>(
    builder: (BuildContext context) => LabelSheet(items: <Item>[item]),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Widget _actions(String? problem) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      if (problem != null) Text('To save: $problem', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      if (problem != null) const SizedBox(height: AppSpacing.lg),
      SheetActions(
        primary: FilledButton(
          onPressed: problem == null && !_isSaving ? () => unawaited(_save()) : null,
          child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text(_isNew ? 'Add Item' : 'Save Changes', maxLines: 1),
        ),
        secondary: OutlinedButton(onPressed: _isSaving ? null : widget.onCancel, child: const Text('Cancel', maxLines: 1)),
      ),
    ],
  );

  @override
  void didUpdateWidget(ItemEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final Item? previous = oldWidget.entry?.item;
    final Item? current = widget.entry?.item;
    if (previous != null && current != null && !identical(previous, current)) _fields.syncSaved(previous, current);
  }

  @override
  void dispose() {
    _fields.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? problem = _problem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(
          subtitle: _isNew ? (widget.template == null ? 'ADD TO YOUR CATALOGUE' : 'NEW SIZE, COLOUR OR MODEL') : widget.entry!.item.name,
          title: _isNew ? (widget.template == null ? 'New Item' : 'New Variant') : 'Edit Item',
          trailing: _isNew
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextButton.icon(
                      icon: const Icon(Icons.qr_code_2_outlined, size: AppSpacing.iconButton),
                      label: const Text('Print Labels', maxLines: 1),
                      onPressed: () => unawaited(_openLabels(widget.entry!.item)),
                    ),
                    if (widget.onMakeVariant != null) const SizedBox(width: AppSpacing.md),
                    if (widget.onMakeVariant != null)
                      TextButton.icon(
                        icon: const Icon(Icons.copy_all_outlined, size: AppSpacing.iconButton),
                        label: const Text('Make Variant', maxLines: 1),
                        onPressed: widget.onMakeVariant,
                      ),
                  ],
                ),
        ),
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.lg),
            child: _constrained(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _detailsSection(),
                  const SizedBox(height: AppSpacing.xl),
                  _unitsSection(),
                  const SizedBox(height: AppSpacing.xl),
                  _stockSection(problem),
                ],
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding), child: _constrained(_actions(problem))),
      ],
    );
  }
}
