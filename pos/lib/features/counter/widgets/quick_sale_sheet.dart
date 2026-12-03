import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/sheet_frame.dart';

class QuickSaleSheet extends StatefulWidget {
  const QuickSaleSheet({super.key, required this.onAdd});

  final void Function(String description, int amountCents) onAdd;

  @override
  State<QuickSaleSheet> createState() => _QuickSaleSheetState();
}

class _QuickSaleSheetState extends State<QuickSaleSheet> {
  static const List<String> _charges = <String>['PORTER', 'LOADING', 'TRANSPORT', 'PACKING'];

  final FocusNode _amountFocus = FocusNode();

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  bool get _isValid => _amountCents > 0;

  int get _amountCents => _amountController.text.asCentsOrNull ?? 0;

  String get _description => _descriptionController.text.trim().isEmpty ? 'QUICK SALE' : _descriptionController.text.trim().toUpperCase();

  void _refresh(String _) => setState(() {});

  void _useCharge(String charge) {
    _descriptionController.text = '$charge CHARGE';
    _amountFocus.requestFocus();
  }

  void _add() {
    if (!_isValid) return;
    widget.onAdd(_description, _amountCents);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _amountFocus.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Quick Sale or Charge',
      children: <Widget>[
        Row(
          children: <Widget>[
            for (int index = 0; index < _charges.length; index++) ...<Widget>[
              if (index > 0) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _useCharge(_charges[index]),
                  child: Text(_charges[index], maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              flex: 2,
              child: AppTextField(
                autofocus: true,
                controller: _descriptionController,
                inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                label: 'What Was Sold (Optional)',
                onSubmitted: (String _) => _amountFocus.requestFocus(),
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
                controller: _amountController,
                focusNode: _amountFocus,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Amount',
                onChanged: _refresh,
                onSubmitted: (String _) => _add(),
                prefixText: 'Rs. ',
                textInputAction: TextInputAction.done,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(onPressed: _isValid ? _add : null, child: const Text('Add to Bill', maxLines: 1)),
          secondary: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    ),
  );
}
