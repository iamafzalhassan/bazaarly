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
import '../../../models/shop.dart';

class AccountSheet extends StatefulWidget {
  const AccountSheet({super.key, required this.onSave, required this.shop});

  final Future<bool> Function(int monthlyFeeCents, String note, String plan) onSave;

  final Shop shop;

  @override
  State<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<AccountSheet> {
  late final TextEditingController _feeController = TextEditingController(text: widget.shop.monthlyFeeCents > 0 ? widget.shop.monthlyFeeCents.asAmount : '');
  late final TextEditingController _noteController = TextEditingController(text: widget.shop.note);
  late final TextEditingController _planController = TextEditingController(text: widget.shop.plan);

  bool _isSaving = false;

  bool get _isValid => _planController.text.trim().isNotEmpty && (_feeController.text.trim().isEmpty || _feeController.text.asCentsOrNull != null);

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onSave(_feeController.text.asCentsOrNull ?? 0, _noteController.text.trim().toUpperCase(), _planController.text.trim().toUpperCase());
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  @override
  void dispose() {
    _feeController.dispose();
    _noteController.dispose();
    _planController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Plan  ·  ${widget.shop.displayName}',
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _planController,
                inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                label: 'Plan Name',
                onChanged: _refresh,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
                controller: _feeController,
                inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                label: 'Monthly Fee',
                onChanged: _refresh,
                prefixText: 'Rs. ',
                selectAllOnFocus: true,
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          controller: _noteController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Private Note (Optional)',
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text('A shop with no monthly fee is never marked overdue. The shop does not see this note.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save Plan', maxLines: 1, overflow: TextOverflow.ellipsis),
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
