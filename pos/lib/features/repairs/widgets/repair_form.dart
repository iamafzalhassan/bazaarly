import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/sri_lanka_phone_formatter.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/sheet_frame.dart';

class RepairForm extends StatefulWidget {
  const RepairForm({super.key, required this.onCreate, required this.onCancel});

  final Future<bool> Function({required int advanceCents, required String customerName, required String device, required int estimateCents, required String fault, required String phone}) onCreate;

  final VoidCallback onCancel;

  @override
  State<RepairForm> createState() => _RepairFormState();
}

class _RepairFormState extends State<RepairForm> {
  final TextEditingController _advanceController = TextEditingController();
  final TextEditingController _deviceController = TextEditingController();
  final TextEditingController _estimateController = TextEditingController();
  final TextEditingController _faultController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  bool _isSaving = false;

  bool get _hasPhoneError => !Validators.isValidPhone(_phoneController.text);
  bool get _isAdvanceOver => _advanceCents > _estimateCents;
  bool get _isValid => _nameController.text.trim().isNotEmpty && _deviceController.text.trim().isNotEmpty && !_hasPhoneError && !_isAdvanceOver;

  int get _advanceCents => _advanceController.text.asCentsOrNull ?? 0;
  int get _estimateCents => _estimateController.text.asCentsOrNull ?? 0;

  String? get _problem {
    if (_hasPhoneError) return 'The phone must be 10 digits starting with 0';
    if (_isAdvanceOver) return 'The advance cannot be more than the estimate';
    return null;
  }

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    await widget.onCreate(
      advanceCents: _advanceCents,
      customerName: _nameController.text.trim().toUpperCase(),
      device: _deviceController.text.trim().toUpperCase(),
      estimateCents: _estimateCents,
      fault: _faultController.text.trim().toUpperCase(),
      phone: _phoneController.text.trim(),
    );
    if (mounted) setState(() => _isSaving = false);
  }

  Widget _text(TextEditingController controller, String label, {bool autofocus = false}) => AppTextField(
    autofocus: autofocus,
    controller: controller,
    inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
    label: label,
    onChanged: _refresh,
    textCapitalization: TextCapitalization.characters,
    textInputAction: TextInputAction.next,
  );

  Widget _money(TextEditingController controller, String label) => AppTextField(
    controller: controller,
    inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    label: label,
    onChanged: _refresh,
    prefixText: 'Rs. ',
    textInputAction: TextInputAction.next,
  );

  @override
  void dispose() {
    _advanceController.dispose();
    _deviceController.dispose();
    _estimateController.dispose();
    _faultController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? problem = _problem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(flex: 2, child: _text(_nameController, 'Customer Name', autofocus: true)),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppTextField(
                controller: _phoneController,
                inputFormatters: const <TextInputFormatter>[SriLankaPhoneFormatter()],
                keyboardType: TextInputType.phone,
                label: 'Phone (Optional)',
                onChanged: _refresh,
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _text(_deviceController, 'Device, Model and IMEI'),
        const SizedBox(height: AppSpacing.md),
        _text(_faultController, 'Fault and Accessories Left'),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(child: _money(_estimateController, 'Estimate (Optional)')),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _money(_advanceController, 'Advance Taken (Optional)')),
          ],
        ),
        if (problem != null) const SizedBox(height: AppSpacing.sm),
        if (problem != null) Text(problem, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Create Job and Print', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : widget.onCancel, child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    );
  }
}
