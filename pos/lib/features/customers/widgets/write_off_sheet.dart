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
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/customer_account.dart';
import '../../counter/widgets/totals_row.dart';

class WriteOffSheet extends StatefulWidget {
  const WriteOffSheet({super.key, required this.account, required this.onWriteOff});

  final CustomerAccount account;

  final Future<bool> Function(int amountCents, String note) onWriteOff;

  @override
  State<WriteOffSheet> createState() => _WriteOffSheetState();
}

class _WriteOffSheetState extends State<WriteOffSheet> {
  final TextEditingController _reasonController = TextEditingController();

  late final TextEditingController _amountController = TextEditingController(text: widget.account.balanceCents.asAmount);

  bool _isSaving = false;

  bool get _isValid => _amountCents > 0 && _amountCents <= widget.account.balanceCents && _reasonController.text.trim().isNotEmpty;

  int get _amountCents => _amountController.text.asCentsOrNull ?? 0;

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onWriteOff(_amountCents, _reasonController.text.trim().toUpperCase());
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
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Write Off Bad Debt  ·  ${widget.account.customer.name}',
      children: <Widget>[
        TotalsRow(cents: widget.account.balanceCents, label: 'Owes Now'),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _amountController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Amount to Write Off',
                onChanged: _refresh,
                prefixText: 'Rs. ',
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
                controller: _reasonController,
                inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                label: 'Reason',
                onChanged: _refresh,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _amountCents > widget.account.balanceCents
              ? 'You cannot write off more than the ${widget.account.balanceCents.asLkr} owed.'
              : 'The amount comes off the account and shows as a loss in Reports. It cannot be undone, but a new credit sale can bring it back.',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _amountCents > widget.account.balanceCents ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
        ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Write Off', maxLines: 1, overflow: TextOverflow.ellipsis),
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
