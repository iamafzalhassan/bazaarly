import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
import '../../../models/cash_movement_kind.dart';

class CashMovementSheet extends StatefulWidget {
  const CashMovementSheet({super.key, required this.onSave});

  final Future<bool> Function(int amountCents, CashMovementKind kind, String note) onSave;

  @override
  State<CashMovementSheet> createState() => _CashMovementSheetState();
}

class _CashMovementSheetState extends State<CashMovementSheet> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  bool _isSaving = false;

  CashMovementKind _kind = CashMovementKind.openingFloat;

  int get _amountCents => _amountController.text.asCentsOrNull ?? 0;

  String get _hint => switch (_kind) {
    CashMovementKind.openingFloat => 'Change put in the drawer at the start of the day.',
    CashMovementKind.cashIn => 'Cash added to the drawer that is not a sale, like change from the bank.',
    CashMovementKind.cashOut => 'Cash taken out that is not an expense, like owner drawings or a bank deposit.',
  };

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (_amountCents <= 0 || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onSave(_amountCents, _kind, _noteController.text.trim().toUpperCase());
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
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Cash Drawer',
      children: <Widget>[
        SegmentedChoice<CashMovementKind>(labelOf: (CashMovementKind kind) => kind.label, onSelected: (CashMovementKind kind) => setState(() => _kind = kind), options: CashMovementKind.values, selected: _kind),
        const SizedBox(height: AppSpacing.sm),
        Text(_hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _amountController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Amount',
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
            onPressed: _amountCents > 0 && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save', maxLines: 1, overflow: TextOverflow.ellipsis),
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
