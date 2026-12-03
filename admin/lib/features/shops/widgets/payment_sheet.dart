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
import '../../../models/shop.dart';

class PaymentSheet extends StatefulWidget {
  const PaymentSheet({super.key, required this.onRecord, required this.shop});

  final Future<bool> Function(int amountCents, String method, int months, String note) onRecord;

  final Shop shop;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  static const List<String> _methods = <String>['CASH', 'BANK', 'CARD', 'LANKAQR'];

  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');

  final TextEditingController _monthsController = TextEditingController(text: '1');
  final TextEditingController _noteController = TextEditingController();

  late final TextEditingController _amountController = TextEditingController(text: widget.shop.monthlyFeeCents > 0 ? widget.shop.monthlyFeeCents.asAmount : '');

  bool _isSaving = false;

  String _method = _methods.first;

  bool get _isValid => _amountCents > 0 && _months > 0;

  int get _amountCents => _amountController.text.asCentsOrNull ?? 0;
  int get _months => int.tryParse(_monthsController.text.trim()) ?? 0;

  DateTime get _nextPaidUntil {
    final DateTime now = DateTime.now();
    final DateTime yesterday = DateTime(now.year, now.month, now.day - 1);
    final DateTime? current = widget.shop.paidUntil;
    final DateTime start = current == null || current.isBefore(yesterday) ? yesterday : current;
    final int lastDay = DateTime(start.year, start.month + _months + 1, 0).day;
    return DateTime(start.year, start.month + _months, start.day > lastDay ? lastDay : start.day);
  }

  void _refresh(String _) => setState(() {});

  void _onMonthsChanged(String _) => setState(() {
    if (widget.shop.monthlyFeeCents > 0 && _months > 0) _amountController.text = (widget.shop.monthlyFeeCents * _months).asAmount;
  });

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onRecord(_amountCents, _method, _months, _noteController.text.trim().toUpperCase());
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _monthsController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Record Payment  ·  ${widget.shop.displayName}',
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _monthsController,
                inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                keyboardType: TextInputType.number,
                label: 'Months Paid For',
                onChanged: _onMonthsChanged,
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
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
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SegmentedChoice<String>(labelOf: (String method) => method, onSelected: (String method) => setState(() => _method = method), options: _methods, selected: _method),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          controller: _noteController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Note, Like a Bank Reference (Optional)',
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _months > 0 ? 'Paid until moves to ${_dayFormat.format(_nextPaidUntil).toUpperCase()}. Payments are kept for good and cannot be edited.' : 'Enter at least one month.',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _months > 0 ? AppTextStyles.listSecondary : AppTextStyles.errorHint,
        ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Record Payment', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          secondary: OutlinedButton(
            onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    ),
  );
}
