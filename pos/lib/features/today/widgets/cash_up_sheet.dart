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
import '../../counter/widgets/totals_row.dart';

class CashUpSheet extends StatefulWidget {
  const CashUpSheet({super.key, required this.expectedCents, required this.onSave});

  final int expectedCents;

  final Future<bool> Function(int countedCents, String note) onSave;

  @override
  State<CashUpSheet> createState() => _CashUpSheetState();
}

class _CashUpSheetState extends State<CashUpSheet> {
  final TextEditingController _countedController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  bool _isSaving = false;

  bool get _hasCount => _countedController.text.trim().isNotEmpty;

  int get _countedCents => _countedController.text.asCentsOrNull ?? 0;
  int get _differenceCents => _countedCents - widget.expectedCents;

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_hasCount || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onSave(_countedCents, _noteController.text.trim().toUpperCase());
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  @override
  void dispose() {
    _countedController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Count the Cash Drawer',
      children: <Widget>[
        TotalsRow(cents: widget.expectedCents, label: 'Should Be in the Drawer'),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _countedController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Cash Counted',
                onChanged: _refresh,
                prefixText: 'Rs. ',
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
                controller: _noteController,
                inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                label: 'Note (Optional)',
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
              ),
            ),
          ],
        ),
        if (_hasCount) const SizedBox(height: AppSpacing.md),
        if (_hasCount)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(_differenceCents == 0 ? 'Drawer Matches' : (_differenceCents > 0 ? 'Drawer Is Over' : 'Drawer Is Short'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.sectionHeading),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                _differenceCents.abs().asLkr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.totalsValueBold.copyWith(color: _differenceCents == 0 ? AppColors.success : AppColors.danger),
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _hasCount && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save Count', maxLines: 1, overflow: TextOverflow.ellipsis),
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
