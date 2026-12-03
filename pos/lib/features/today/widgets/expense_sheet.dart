import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/expense.dart';

class ExpenseSheet extends StatefulWidget {
  const ExpenseSheet({super.key, required this.onAdd});

  final Future<bool> Function(int amountCents, String category, String note) onAdd;

  @override
  State<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<ExpenseSheet> {
  static const int _perRow = 3;

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  bool _isSaving = false;

  String _category = Expense.categories.first;

  bool get _isValid => _amountCents > 0;

  int get _amountCents => _amountController.text.asCentsOrNull ?? 0;

  void _refresh(String _) => setState(() {});

  void _selectCategory(String category) => setState(() => _category = category);

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onAdd(_amountCents, _category, _noteController.text.trim().toUpperCase());
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  Widget _categoryRow(int start) {
    final List<String> options = Expense.categories.skip(start).take(_perRow).toList();
    return SegmentedChoice<String>(labelOf: (String category) => category, onSelected: _selectCategory, options: options, selected: options.contains(_category) ? _category : '');
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Cash Taken for Expenses',
      children: <Widget>[
        for (int start = 0; start < Expense.categories.length; start += _perRow) ...<Widget>[if (start > 0) const SizedBox(height: AppSpacing.sm), _categoryRow(start)],
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _amountController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Amount from the Drawer',
                onChanged: _refresh,
                prefixText: 'Rs. ',
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 2,
              child: AppTextField(
                controller: _noteController,
                inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                label: 'Note (Optional)',
                onSubmitted: (String _) => unawaited(_save()),
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Add Expense', maxLines: 1, overflow: TextOverflow.ellipsis),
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
