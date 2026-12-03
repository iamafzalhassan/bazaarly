import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/repair_job.dart';

class CollectSheet extends StatefulWidget {
  const CollectSheet({super.key, required this.partsCents, required this.onCollect, required this.job});

  final int partsCents;

  final Future<bool> Function(int finalCents, int warrantyMonths) onCollect;

  final RepairJob job;

  @override
  State<CollectSheet> createState() => _CollectSheetState();
}

class _CollectSheetState extends State<CollectSheet> {
  final TextEditingController _warrantyController = TextEditingController();

  late final TextEditingController _amountController = TextEditingController(text: _suggestedCents > 0 ? _suggestedCents.asAmount : '');

  bool _isSaving = false;

  bool get _isValid => _finalCents >= widget.job.advanceCents;

  int get _finalCents => _amountController.text.asCentsOrNull ?? 0;
  int get _suggestedCents => widget.job.estimateCents > 0 ? widget.job.estimateCents : widget.partsCents;
  int get _warrantyMonths => int.tryParse(_warrantyController.text.trim()) ?? 0;

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onCollect(_finalCents, _warrantyMonths);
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
    _warrantyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Hand Over ${widget.job.number}',
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _amountController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Final Charge for the Repair',
                onChanged: _refresh,
                prefixText: 'Rs. ',
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
                controller: _warrantyController,
                inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                keyboardType: TextInputType.number,
                label: 'Repair Warranty in Months (Optional)',
                onChanged: _refresh,
                selectAllOnFocus: true,
                textInputAction: TextInputAction.done,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _isValid
              ? 'Advance ${widget.job.advanceCents.asLkr} taken. ${(_finalCents - widget.job.advanceCents).asLkr} goes to the counter bill.${widget.partsCents > 0 ? ' Parts used come to ${widget.partsCents.asLkr}.' : ''}'
              : 'The final charge cannot be less than the advance of ${widget.job.advanceCents.asLkr}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _isValid ? AppTextStyles.listSecondary : AppTextStyles.errorHint,
        ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Mark Collected', maxLines: 1, overflow: TextOverflow.ellipsis),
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
