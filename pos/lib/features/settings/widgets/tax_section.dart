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
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../models/shop_profile.dart';
import '../../../models/tax_mode.dart';

class TaxSection extends StatefulWidget {
  const TaxSection({super.key, required this.profile, required this.onSave});

  final ShopProfile profile;

  final Future<bool> Function(ShopProfile profile) onSave;

  @override
  State<TaxSection> createState() => _TaxSectionState();
}

class _TaxSectionState extends State<TaxSection> {
  late final TextEditingController _ssclController = TextEditingController(text: widget.profile.ssclThresholdCents.asAmount);
  late final TextEditingController _tinController = TextEditingController(text: widget.profile.tin);
  late final TextEditingController _vatController = TextEditingController(text: widget.profile.vatThresholdCents.asAmount);
  late final TextEditingController _vatNumberController = TextEditingController(text: widget.profile.vatNumber);

  bool _isSaving = false;

  late TaxMode _mode = widget.profile.taxMode;

  ShopProfile get _draft => widget.profile.copyWith(
    ssclThresholdCents: _ssclController.text.asCentsOrNull ?? widget.profile.ssclThresholdCents,
    vatThresholdCents: _vatController.text.asCentsOrNull ?? widget.profile.vatThresholdCents,
    tin: _tinController.text.trim().toUpperCase(),
    vatNumber: _vatNumberController.text.trim().toUpperCase(),
    taxMode: _mode,
  );

  bool get _isValid => _mode != TaxMode.vat || _vatNumberController.text.trim().isNotEmpty;

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    await widget.onSave(_draft);
    if (mounted) setState(() => _isSaving = false);
  }

  Widget _text(TextEditingController controller, String label) =>
      AppTextField(controller: controller, inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()], label: label, onChanged: _refresh, textCapitalization: TextCapitalization.characters, textInputAction: TextInputAction.next);

  Widget _money(TextEditingController controller, String label) => AppTextField(
    controller: controller,
    inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    label: label,
    onChanged: _refresh,
    prefixText: 'Rs. ',
    selectAllOnFocus: true,
    textInputAction: TextInputAction.next,
  );

  @override
  void dispose() {
    _ssclController.dispose();
    _tinController.dispose();
    _vatController.dispose();
    _vatNumberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'TAX'),
      SegmentedChoice<TaxMode>(labelOf: (TaxMode mode) => mode.label, onSelected: (TaxMode mode) => setState(() => _mode = mode), options: TaxMode.values, selected: _mode),
      const SizedBox(height: AppSpacing.sm),
      Text(
        _mode == TaxMode.vat ? 'Bills print as TAX INVOICE with the VAT number and the ${TaxMode.vatRatePercent}% VAT inside the total.' : 'Bills print as ordinary bills with no tax lines.',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.listSecondary,
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: <Widget>[
          Expanded(child: _text(_tinController, 'TIN (Optional)')),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: _text(_vatNumberController, _mode == TaxMode.vat ? 'VAT Number' : 'VAT Number (Optional)')),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: <Widget>[
          Expanded(child: _money(_ssclController, 'SSCL Threshold per Year')),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: _money(_vatController, 'VAT Threshold per Year')),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      const Text('Thresholds change with each budget. Confirm them with the IRD or your accountant.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      const SizedBox(height: AppSpacing.md),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save Tax', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    ],
  );
}
