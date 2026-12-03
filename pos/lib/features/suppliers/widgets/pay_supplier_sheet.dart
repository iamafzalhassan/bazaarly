import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/payment_method.dart';
import '../../../models/supplier_account.dart';
import '../../../models/tender.dart';

class PaySupplierSheet extends StatefulWidget {
  const PaySupplierSheet({super.key, this.isBill = false, required this.account, required this.onPay});

  final bool isBill;

  final SupplierAccount account;

  final Future<bool> Function(int amountCents, String note, Tender? cheque) onPay;

  @override
  State<PaySupplierSheet> createState() => _PaySupplierSheetState();
}

class _PaySupplierSheetState extends State<PaySupplierSheet> {
  static const String _cheque = 'CHEQUE';
  static const List<String> _methods = <String>['CASH', 'BANK', _cheque];

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  final TextEditingController _bankController = TextEditingController();
  final TextEditingController _chequeNumberController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();

  late final TextEditingController _amountController = TextEditingController(text: !widget.isBill && widget.account.balanceCents > 0 ? widget.account.balanceCents.asAmount : '');

  bool _isSaving = false;

  String _method = _methods.first;

  DateTime _chequeDate = DateTime.now();

  bool get _isCheque => !widget.isBill && _method == _cheque;
  bool get _isValid => _amountCents > 0 && (!_isCheque || _chequeNumberController.text.trim().isNotEmpty && _bankController.text.trim().isNotEmpty);

  int get _amountCents => _amountController.text.asCentsOrNull ?? 0;

  void _refresh(String _) => setState(() {});

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(context: context, firstDate: DateTime(now.year - 1), initialDate: _chequeDate, lastDate: DateTime(now.year + 1, 12, 31));
    if (picked != null && mounted) setState(() => _chequeDate = picked);
  }

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final String reference = _referenceController.text.trim().toUpperCase();
    final String bank = _bankController.text.trim().toUpperCase();
    final String number = _chequeNumberController.text.trim().toUpperCase();
    final Tender? cheque = _isCheque ? Tender(amountCents: _amountCents, bank: bank, chequeNumber: number, chequeDate: _chequeDate, method: PaymentMethod.cheque) : null;
    final String note = widget.isBill ? reference : (_isCheque ? '$_cheque $bank $number' : '$_method $reference').trim();
    final bool isDone = await widget.onPay(_amountCents, note, cheque);
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  Widget _textField(TextEditingController controller, String label) =>
      AppTextField(controller: controller, inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()], label: label, onChanged: _refresh, textCapitalization: TextCapitalization.characters, textInputAction: TextInputAction.next);

  @override
  void dispose() {
    _amountController.dispose();
    _bankController.dispose();
    _chequeNumberController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: widget.isBill ? 'Bill from ${widget.account.supplier.name}' : 'Pay ${widget.account.supplier.name}',
      children: <Widget>[
        if (!widget.isBill) SegmentedChoice<String>(labelOf: (String method) => method, onSelected: (String method) => setState(() => _method = method), options: _methods, selected: _method),
        if (!widget.isBill) const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _amountController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: widget.isBill ? 'Amount You Owe' : 'Amount Paid',
                onChanged: _refresh,
                prefixText: 'Rs. ',
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _isCheque
                  ? _textField(_chequeNumberController, 'Cheque Number')
                  : AppTextField(
                      controller: _referenceController,
                      inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                      label: widget.isBill ? 'What For, like Invoice Number' : 'Reference (Optional)',
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.done,
                    ),
            ),
          ],
        ),
        if (_isCheque) const SizedBox(height: AppSpacing.md),
        if (_isCheque)
          Row(
            children: <Widget>[
              Expanded(child: _textField(_bankController, 'Your Bank')),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined, size: AppSpacing.iconButton),
                  label: Text(_dateFormat.format(_chequeDate).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis),
                  onPressed: () => unawaited(_pickDate()),
                ),
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text(widget.isBill ? 'Add Bill' : 'Record Payment', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    ),
  );
}
