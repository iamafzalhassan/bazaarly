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
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/cart_line.dart';
import '../../../models/item_unit.dart';
import '../../../models/price_tier.dart';
import '../controller/cart_line_serials.dart';
import 'totals_row.dart';

class LineEditSheet extends StatefulWidget {
  const LineEditSheet({super.key, this.focusesSerials = false, this.noteLabel, required this.line, required this.tier, this.onApproveBargain, this.onCheckSerials, required this.onSave, required this.onRemove});

  final bool focusesSerials;

  final String? noteLabel;

  final CartLine line;

  final PriceTier tier;

  final Future<bool> Function()? onApproveBargain;
  final Future<String?> Function(List<String> serials)? onCheckSerials;

  final ValueChanged<CartLine> onSave;

  final VoidCallback onRemove;

  @override
  State<LineEditSheet> createState() => _LineEditSheetState();
}

class _LineEditSheetState extends State<LineEditSheet> {
  final FocusNode _serialFocus = FocusNode();

  late final List<String> _serials = <String>[...widget.line.serials];

  late final TextEditingController _noteController = TextEditingController(text: widget.line.note);
  late final TextEditingController _priceController = TextEditingController(text: widget.line.unitPriceCents.asAmount);
  late final TextEditingController _qtyController = TextEditingController(text: widget.line.qtyMilli.asQuantity);
  late final TextEditingController _serialController = TextEditingController();
  late final TextEditingController _warrantyController = TextEditingController(text: widget.line.warrantyMonths > 0 ? '${widget.line.warrantyMonths}' : '');

  bool _isChecking = false;

  late ItemUnit _unit = widget.line.unit;

  String? _serialProblem;

  bool get _allowsDecimal => widget.line.item?.isDecimal ?? false;
  bool get _hasExtraSerials => _takesSerials && _serials.length > _serialUnits;
  bool get _isBelowLowest => _priceCents < _unit.minCents;
  bool get _isValid => _qtyMilli > 0 && _priceCents > 0 && !_isBelowLowest && !_hasExtraSerials && !_isChecking;
  bool get _takesSerials => widget.line.tracksSerials;

  int get _amountCents => (_qtyMilli * _priceCents + milliPerUnit ~/ 2) ~/ milliPerUnit;
  int get _missingSerials => _takesSerials && _serialUnits > _serials.length ? _serialUnits - _serials.length : 0;
  int get _priceCents => _priceController.text.asCentsOrNull ?? 0;
  int get _qtyMilli => _qtyController.text.asMilliOrNull ?? 0;
  int get _serialUnits => _qtyMilli * _unit.factor ~/ milliPerUnit;
  int get _warrantyMonths => int.tryParse(_warrantyController.text.trim()) ?? 0;

  List<ItemUnit> get _units => widget.line.item?.units ?? <ItemUnit>[widget.line.unit];

  void _refresh(String _) => setState(() {});

  void _selectUnit(ItemUnit unit) => setState(() {
    _unit = unit;
    _priceController.text = widget.tier.priceOf(unit).asAmount;
  });

  Future<void> _save() async {
    if (!_isValid) return;
    setState(() => _isChecking = true);
    final Future<bool> Function()? approve = widget.onApproveBargain;
    final Future<String?> Function(List<String> serials)? check = widget.onCheckSerials;
    final bool isApproved = widget.line.isQuickSale || _priceCents >= widget.tier.priceOf(_unit) || approve == null || await approve();
    final String? problem = isApproved && _serials.isNotEmpty && check != null ? await check(_serials) : null;
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _serialProblem = problem;
    });
    if (!isApproved || problem != null) return;
    final bool isOverridden = widget.line.isQuickSale || _priceCents != widget.tier.priceOf(_unit);
    widget.onSave(
      widget.line.copyWith(
        isPriceOverridden: isOverridden,
        qtyMilli: _qtyMilli,
        unitPriceCents: _priceCents,
        warrantyMonths: _serials.isEmpty ? 0 : _warrantyMonths,
        note: _noteController.text.trim().toUpperCase(),
        serials: List<String>.unmodifiable(_serials),
        unit: _unit,
      ),
    );
    Navigator.of(context).pop();
  }

  void _addSerial(String _) {
    final String serial = _serialController.text.trim().toUpperCase();
    if (serial.isEmpty) return;
    setState(() {
      if (!_serials.contains(serial)) _serials.add(serial);
      _serialProblem = null;
      _serialController.clear();
    });
    _serialFocus.requestFocus();
  }

  void _removeSerial(int index) => setState(() {
    _serials.removeAt(index);
    _serialProblem = null;
  });

  void _remove() {
    widget.onRemove();
    Navigator.of(context).pop();
  }

  Widget _serialRow(int index) => SizedBox(
    height: AppSpacing.touchTarget,
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.indexColumn,
          child: Text('${index + 1}', maxLines: 1, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Text(_serials[index], maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
        ),
        IconButton(
          icon: const Icon(Icons.close, size: AppSpacing.iconButton),
          onPressed: () => _removeSerial(index),
          tooltip: 'Remove serial',
        ),
      ],
    ),
  );

  List<Widget> _serialSection() {
    final String? problem = _serialProblem;
    final int missing = _missingSerials;
    return <Widget>[
      const SizedBox(height: AppSpacing.md),
      Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: AppTextField(
              autofocus: widget.focusesSerials,
              controller: _serialController,
              focusNode: _serialFocus,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Serial / IMEI',
              onSubmitted: _addSerial,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppTextField(
              controller: _warrantyController,
              inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
              keyboardType: TextInputType.number,
              label: 'Warranty (Months)',
              onChanged: _refresh,
              textInputAction: TextInputAction.done,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.add, size: AppSpacing.iconButton),
          label: const Text('Add Serial', maxLines: 1),
          onPressed: () => _addSerial(''),
        ),
      ),
      for (int index = 0; index < _serials.length; index++) _serialRow(index),
      if (_hasExtraSerials) Text('Too many serials: ${_serials.length} serials for $_serialUnits units. Remove the extra ones.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
      if (missing > 0)
        Text(
          '${_serials.length} of $_serialUnits serials entered. Add $missing more before charging.',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.listSecondary.copyWith(color: AppColors.warning),
        ),
      if (problem != null) Text(problem, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
    ];
  }

  @override
  void dispose() {
    _serialFocus.dispose();
    _noteController.dispose();
    _priceController.dispose();
    _qtyController.dispose();
    _serialController.dispose();
    _warrantyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: widget.line.description,
      children: <Widget>[
        if (_units.length > 1) SegmentedChoice<ItemUnit>(labelOf: (ItemUnit unit) => unit.name, onSelected: _selectUnit, options: _units, selected: _unit),
        if (_units.length > 1) const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: !widget.focusesSerials,
                controller: _qtyController,
                inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: _allowsDecimal ? 3 : 0)],
                keyboardType: TextInputType.numberWithOptions(decimal: _allowsDecimal),
                label: 'Quantity in ${_unit.name}',
                onChanged: _refresh,
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
                controller: _priceController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Price per ${_unit.name}',
                onChanged: _refresh,
                onSubmitted: (String _) => unawaited(_save()),
                prefixText: 'Rs. ',
                selectAllOnFocus: true,
                textInputAction: TextInputAction.done,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _isBelowLowest ? 'The lowest price for ${_unit.name} is ${_unit.minCents.asLkr}' : '${widget.tier.label} price is ${widget.tier.priceOf(_unit).asLkr}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _isBelowLowest ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
        ),
        if (widget.noteLabel != null) const SizedBox(height: AppSpacing.md),
        if (widget.noteLabel != null)
          AppTextField(
            controller: _noteController,
            inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
            label: '${widget.noteLabel} (Optional)',
            onSubmitted: (String _) => unawaited(_save()),
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
          ),
        if (_takesSerials) ..._serialSection(),
        const SizedBox(height: AppSpacing.lg),
        TotalsRow(cents: _amountCents, isBold: true, label: 'Line Total'),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid ? () => unawaited(_save()) : null,
            child: _isChecking ? const AppLoader(color: AppColors.textSecondary) : const Text('Update', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _remove, style: AppTheme.dangerButton, child: const Text('Remove', maxLines: 1)),
        ),
      ],
    ),
  );
}
