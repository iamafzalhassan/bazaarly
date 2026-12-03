import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../data/repositories/sales_repository.dart';
import '../../../models/cart_line.dart';
import '../../../models/payment_method.dart';
import '../../../models/sale.dart';
import '../../../models/tender.dart';
import '../../counter/widgets/totals_row.dart';

class ReturnSheet extends StatefulWidget {
  const ReturnSheet({super.key, this.creditOwedCents = 0, required this.returned, this.returnedSerials = const <String>{}, required this.sale, required this.onReturn, this.onExchange});

  final int creditOwedCents;

  final Map<String, int> returned;

  final Set<String> returnedSerials;

  final Sale sale;

  final Future<bool> Function(List<CartLine> lines, PaymentMethod refundMethod) onReturn;

  final ValueChanged<List<CartLine>>? onExchange;

  @override
  State<ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<ReturnSheet> {
  late final List<int> _available = _remainingQuantities();

  late final List<List<String>> _activeSerials = <List<String>>[for (final CartLine line in widget.sale.lines) line.serials.where((String serial) => !widget.returnedSerials.contains(serial)).toList()];

  late final List<Set<String>> _pickedSerials = <Set<String>>[for (final CartLine _ in widget.sale.lines) <String>{}];

  late final List<TextEditingController> _controllers = <TextEditingController>[for (final CartLine _ in widget.sale.lines) TextEditingController()];

  bool _isSaving = false;

  late PaymentMethod _method = widget.sale.customer != null && widget.creditOwedCents > 0 ? PaymentMethod.credit : PaymentMethod.cash;

  List<CartLine> get _lines => <CartLine>[
    for (int index = 0; index < widget.sale.lines.length; index++)
      if (_qtyAt(index) > 0) widget.sale.lines[index].copyWith(qtyMilli: _qtyAt(index), serials: _pickedSerials[index].toList()),
  ];

  List<PaymentMethod> get _methods => <PaymentMethod>[
    PaymentMethod.cash,
    for (final PaymentMethod method in <PaymentMethod>[PaymentMethod.card, PaymentMethod.bankTransfer, PaymentMethod.lankaQr])
      if (widget.sale.tenders.any((Tender tender) => tender.method == method)) method,
    if (widget.sale.customer != null) PaymentMethod.credit,
  ];

  bool get _isValid => _lines.isNotEmpty && Iterable<int>.generate(widget.sale.lines.length).every((int index) => _qtyAt(index) <= _availableAt(index) && !_isSplitPack(index));

  int get _refundCents {
    final int linesCents = _lines.fold(0, (int sum, CartLine line) => sum + line.amountCents);
    return widget.sale.subtotalCents == 0 ? linesCents : (linesCents * widget.sale.totalCents + widget.sale.subtotalCents ~/ 2) ~/ widget.sale.subtotalCents;
  }

  int get _toAccountCents => _method == PaymentMethod.credit ? min(_refundCents, widget.creditOwedCents) : 0;

  List<int> _remainingQuantities() {
    final Map<String, int> returned = Map<String, int>.of(widget.returned);
    final List<int> remaining = <int>[];
    for (final CartLine line in widget.sale.lines) {
      final String key = SalesRepository.returnKey(line.item?.id, line.description, line.unit.name);
      final int taken = min(line.qtyMilli, returned[key] ?? 0);
      returned[key] = (returned[key] ?? 0) - taken;
      remaining.add(line.qtyMilli - taken);
    }
    return remaining;
  }

  int _availableAt(int index) => _available[index];

  int _qtyAt(int index) => _activeSerials[index].isNotEmpty ? _pickedSerials[index].length * milliPerUnit ~/ _factorAt(index) : _controllers[index].text.asMilliOrNull ?? 0;

  int _factorAt(int index) => max(1, widget.sale.lines[index].unit.factor);

  int _serialGroupAt(int index) => _factorAt(index) ~/ _factorAt(index).gcd(milliPerUnit);

  bool _isSplitPack(int index) => _activeSerials[index].isNotEmpty && _pickedSerials[index].length % _serialGroupAt(index) != 0;

  void _refresh(String _) => setState(() {});

  void _returnAll(int index) => setState(() => _controllers[index].text = _availableAt(index).asQuantity);

  void _toggleSerial(int index, String serial, bool isPicked) => setState(() => isPicked ? _pickedSerials[index].add(serial) : _pickedSerials[index].remove(serial));

  void _selectMethod(PaymentMethod method) => setState(() => _method = method);

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onReturn(_lines, _method);
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  void _exchange() {
    final ValueChanged<List<CartLine>>? exchange = widget.onExchange;
    if (!_isValid || _isSaving || exchange == null) return;
    final List<CartLine> lines = _lines;
    Navigator.of(context).pop();
    exchange(lines);
  }

  Widget _row(int index) {
    final CartLine line = widget.sale.lines[index];
    final int available = _availableAt(index);
    final bool isOver = _qtyAt(index) > available;
    final bool isSplitPack = _isSplitPack(index);
    final List<String> serials = _activeSerials[index];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(line.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      isSplitPack ? 'TICK SERIALS IN GROUPS OF ${_serialGroupAt(index)}' : (isOver ? 'ONLY ${available.asQuantity} ${line.unit.name} CAN BE RETURNED' : '${available.asQuantity} ${line.unit.name} CAN BE RETURNED'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: isOver || isSplitPack ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
                    ),
                  ],
                ),
              ),
              if (serials.isEmpty) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: AppSpacing.amountColumn,
                  child: AppTextField(
                    controller: _controllers[index],
                    inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: line.item?.isDecimal ?? false ? 3 : 0)],
                    keyboardType: TextInputType.numberWithOptions(decimal: line.item?.isDecimal ?? false),
                    label: 'Return ${line.unit.name}',
                    onChanged: _refresh,
                    selectAllOnFocus: true,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                TextButton(onPressed: available > 0 ? () => _returnAll(index) : null, child: const Text('All', maxLines: 1)),
              ],
            ],
          ),
          for (final String serial in serials)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (bool? value) => _toggleSerial(index, serial, value ?? false),
              title: Text(serial, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.body),
              value: _pickedSerials[index].contains(serial),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Return from ${widget.sale.number}',
      children: <Widget>[
        for (int index = 0; index < widget.sale.lines.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _row(index)],
        const SizedBox(height: AppSpacing.md),
        if (_methods.length > 1)
          SegmentedChoice<PaymentMethod>(
            labelOf: (PaymentMethod method) => switch (method) {
              PaymentMethod.credit => 'Take Off Account',
              PaymentMethod.cash => 'Cash Back',
              _ => '${method.label} Back',
            },
            onSelected: _selectMethod,
            options: _methods,
            selected: _method,
          ),
        if (_methods.length > 1) const SizedBox(height: AppSpacing.md),
        if (_toAccountCents > 0) TotalsRow(cents: _toAccountCents, isBold: _toAccountCents == _refundCents, label: 'Take Off Account'),
        if (_toAccountCents > 0 && _toAccountCents < _refundCents) const SizedBox(height: AppSpacing.sm),
        if (_toAccountCents < _refundCents || _refundCents == 0) TotalsRow(cents: _refundCents - _toAccountCents, isBold: true, label: 'Give Back'),
        if (widget.onExchange != null) const SizedBox(height: AppSpacing.md),
        if (widget.onExchange != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.swap_horiz, size: AppSpacing.iconButton),
            label: Text(_isValid ? 'Exchange for New Items  ·  ${_refundCents.asLkr} Credit' : 'Exchange for New Items', maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: _isValid && !_isSaving ? _exchange : null,
          ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Record Return', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    ),
  );
}
