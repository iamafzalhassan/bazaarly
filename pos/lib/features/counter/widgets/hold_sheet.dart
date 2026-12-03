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
import '../../../models/payment_method.dart';

class HoldSheet extends StatefulWidget {
  const HoldSheet({super.key, required this.canTakeAdvance, required this.defaultLabel, required this.onHold});

  final bool canTakeAdvance;

  final String defaultLabel;

  final Future<bool> Function(String label, int advanceCents, PaymentMethod method) onHold;

  @override
  State<HoldSheet> createState() => _HoldSheetState();
}

class _HoldSheetState extends State<HoldSheet> {
  static const List<PaymentMethod> _methods = <PaymentMethod>[PaymentMethod.cash, PaymentMethod.bankTransfer, PaymentMethod.lankaQr, PaymentMethod.card];

  late final TextEditingController _advanceController = TextEditingController();
  late final TextEditingController _labelController = TextEditingController(text: widget.defaultLabel);

  bool _isApproval = false;
  bool _isSaving = false;

  PaymentMethod _method = PaymentMethod.cash;

  int get _advanceCents => _advanceController.text.asCentsOrNull ?? 0;

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (_isSaving || _labelController.text.trim().isEmpty) return;
    setState(() => _isSaving = true);
    final String label = _labelController.text.trim().toUpperCase();
    final bool isDone = await widget.onHold(_isApproval ? 'ON APPROVAL  ·  $label' : label, _advanceCents, _method);
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  @override
  void dispose() {
    _advanceController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Hold This Bill',
      children: <Widget>[
        SegmentedChoice<bool>(labelOf: (bool isApproval) => isApproval ? 'Goods on Approval' : 'Just Hold', onSelected: (bool value) => setState(() => _isApproval = value), options: const <bool>[false, true], selected: _isApproval),
        if (_isApproval) const SizedBox(height: AppSpacing.sm),
        if (_isApproval) const Text('The customer takes the goods to show. Open the held bill when they come back and remove what they return.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          autofocus: true,
          controller: _labelController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Name for the Held Bill',
          onChanged: _refresh,
          selectAllOnFocus: true,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
        ),
        if (widget.canTakeAdvance) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          const Text('ADVANCE FOR AN ORDER (OPTIONAL)', maxLines: 1, style: AppTextStyles.overline),
          const SizedBox(height: AppSpacing.sm),
          SegmentedChoice<PaymentMethod>(labelOf: (PaymentMethod method) => method.label, onSelected: (PaymentMethod method) => setState(() => _method = method), options: _methods, selected: _method),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _advanceController,
            inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            label: 'Advance Received',
            onChanged: _refresh,
            prefixText: 'Rs. ',
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text('The advance goes on the customer account. When they collect, pay the rest by Credit to use it.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ],
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _labelController.text.trim().isEmpty || _isSaving ? null : () => unawaited(_save()),
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text(_advanceCents > 0 ? 'Take Advance and Hold' : 'Hold Bill', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    ),
  );
}
