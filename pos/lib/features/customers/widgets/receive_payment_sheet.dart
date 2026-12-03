import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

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
import '../../../models/customer_account.dart';
import '../../../models/payment_method.dart';
import '../../../models/tender.dart';

class ReceivePaymentSheet extends StatefulWidget {
  const ReceivePaymentSheet({super.key, required this.account, required this.onReceive});

  final CustomerAccount account;

  final Future<bool> Function(Tender tender) onReceive;

  @override
  State<ReceivePaymentSheet> createState() => _ReceivePaymentSheetState();
}

class _ReceivePaymentSheetState extends State<ReceivePaymentSheet> {
  static const List<PaymentMethod> _methods = <PaymentMethod>[PaymentMethod.cash, PaymentMethod.bankTransfer, PaymentMethod.lankaQr, PaymentMethod.card, PaymentMethod.cheque];

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  late final TextEditingController _amountController = TextEditingController(text: widget.account.balanceCents > 0 ? widget.account.balanceCents.asAmount : '');
  late final TextEditingController _bankController = TextEditingController();
  late final TextEditingController _chequeNumberController = TextEditingController();
  late final TextEditingController _referenceController = TextEditingController();

  bool _isSaving = false;

  DateTime _chequeDate = DateTime.now();

  PaymentMethod _method = PaymentMethod.cash;

  bool get _isValid => _amountCents > 0 && (_method != PaymentMethod.cheque || _chequeNumberController.text.trim().isNotEmpty && _bankController.text.trim().isNotEmpty);

  int get _amountCents => _amountController.text.asCentsOrNull ?? 0;

  void _refresh(String _) => setState(() {});

  void _selectMethod(PaymentMethod method) => setState(() => _method = method);

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(context: context, firstDate: DateTime(now.year - 1), initialDate: _chequeDate, lastDate: DateTime(now.year + 1, 12, 31));
    if (picked != null && mounted) setState(() => _chequeDate = picked);
  }

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final Tender tender = Tender(
      amountCents: _amountCents,
      bank: _bankController.text.trim().toUpperCase(),
      chequeNumber: _chequeNumberController.text.trim().toUpperCase(),
      reference: _referenceController.text.trim().toUpperCase(),
      chequeDate: _method == PaymentMethod.cheque ? _chequeDate : null,
      method: _method,
    );
    final bool isDone = await widget.onReceive(tender);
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
      title: 'Receive from ${widget.account.customer.name}',
      children: <Widget>[
        SegmentedChoice<PaymentMethod>(labelOf: (PaymentMethod method) => method.label, onSelected: _selectMethod, options: _methods, selected: _method),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _amountController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Amount Received',
                onChanged: _refresh,
                prefixText: 'Rs. ',
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _method == PaymentMethod.cheque ? _textField(_chequeNumberController, 'Cheque Number') : _textField(_referenceController, 'Reference (Optional)')),
          ],
        ),
        if (_method == PaymentMethod.cheque) const SizedBox(height: AppSpacing.md),
        if (_method == PaymentMethod.cheque)
          Row(
            children: <Widget>[
              Expanded(child: _textField(_bankController, 'Bank and Branch')),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined, size: AppSpacing.iconButton),
                  label: Text(_dateFormat.format(_chequeDate).toUpperCase(), maxLines: 1),
                  onPressed: () => unawaited(_pickDate()),
                ),
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        Text('Owes ${widget.account.balanceCents.asLkr} now, ${(widget.account.balanceCents - _amountCents).asLkr} after this payment', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Receive Payment', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    ),
  );
}
