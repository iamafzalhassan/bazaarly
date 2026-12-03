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
import '../../../models/supplier.dart';

class SupplierForm extends StatefulWidget {
  const SupplierForm({super.key, required this.supplierId, required this.onSave, this.supplier, required this.onCancel});

  final String supplierId;

  final Future<void> Function(Supplier supplier, int openingBalanceCents) onSave;

  final Supplier? supplier;

  final VoidCallback onCancel;

  @override
  State<SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends State<SupplierForm> {
  late final TextEditingController _nameController = TextEditingController(text: widget.supplier?.name ?? '');
  late final TextEditingController _openingController = TextEditingController();
  late final TextEditingController _phoneController = TextEditingController(text: widget.supplier?.phone ?? '');

  bool _isSaving = false;

  bool get _hasPhoneError => !Validators.isValidPhone(_phoneController.text);
  bool get _isNew => widget.supplier == null;
  bool get _isValid => _nameController.text.trim().isNotEmpty && !_hasPhoneError;

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    final Supplier supplier = Supplier(isArchived: widget.supplier?.isArchived ?? false, id: widget.supplierId, name: _nameController.text.trim().toUpperCase(), phone: _phoneController.text.trim());
    await widget.onSave(supplier, _isNew ? _openingController.text.asCentsOrNull ?? 0 : 0);
    if (mounted) setState(() => _isSaving = false);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _openingController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: AppTextField(
              autofocus: _isNew,
              controller: _nameController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Supplier Name',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppTextField(
              controller: _phoneController,
              inputFormatters: const <TextInputFormatter>[SriLankaPhoneFormatter()],
              keyboardType: TextInputType.phone,
              label: 'Phone (Optional)',
              onChanged: _refresh,
              textInputAction: _isNew ? TextInputAction.next : TextInputAction.done,
            ),
          ),
        ],
      ),
      if (_hasPhoneError) const SizedBox(height: AppSpacing.sm),
      if (_hasPhoneError) const Text('The phone must be 10 digits starting with 0', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
      if (_isNew) const SizedBox(height: AppSpacing.md),
      if (_isNew)
        AppTextField(
          controller: _openingController,
          inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          label: 'You Already Owe Them (Optional)',
          prefixText: 'Rs. ',
          selectAllOnFocus: true,
          textInputAction: TextInputAction.done,
        ),
      const SizedBox(height: AppSpacing.lg),
      SheetActions(
        primary: FilledButton(
          onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
          child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text(_isNew ? 'Add Supplier' : 'Save Changes', maxLines: 1),
        ),
        secondary: OutlinedButton(onPressed: _isSaving ? null : widget.onCancel, child: const Text('Cancel', maxLines: 1)),
      ),
    ],
  );
}
