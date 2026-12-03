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
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/customer.dart';
import '../../../models/price_tier.dart';

class CustomerForm extends StatefulWidget {
  const CustomerForm({super.key, required this.customerId, this.customer, required this.onSave, required this.onCancel});

  final String customerId;

  final Customer? customer;

  final Future<void> Function(Customer customer, int openingBalanceCents) onSave;

  final VoidCallback onCancel;

  @override
  State<CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<CustomerForm> {
  late final TextEditingController _addressController = TextEditingController(text: widget.customer?.address ?? '');
  late final TextEditingController _limitController = TextEditingController(text: (widget.customer?.creditLimitCents ?? 0) > 0 ? widget.customer!.creditLimitCents.asAmount : '');
  late final TextEditingController _nameController = TextEditingController(text: widget.customer?.name ?? '');
  late final TextEditingController _openingController = TextEditingController();
  late final TextEditingController _phoneController = TextEditingController(text: widget.customer?.phone ?? '');

  late PriceTier _tier = widget.customer?.tier ?? PriceTier.retail;

  bool _isSaving = false;

  bool get _hasPhoneError => !Validators.isValidPhone(_phoneController.text);
  bool get _isNew => widget.customer == null;
  bool get _isValid => _nameController.text.trim().isNotEmpty && !_hasPhoneError;

  void _refresh(String _) => setState(() {});

  void _selectTier(PriceTier tier) => setState(() => _tier = tier);

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final Customer customer = Customer(
      isArchived: widget.customer?.isArchived ?? false,
      creditLimitCents: _limitController.text.asCentsOrNull ?? 0,
      id: widget.customerId,
      name: _nameController.text.trim().toUpperCase(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim().toUpperCase(),
      tier: _tier,
    );
    try {
      await widget.onSave(customer, _isNew ? _openingController.text.asCentsOrNull ?? 0 : 0);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _moneyField(TextEditingController controller, String label) => AppTextField(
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
    _limitController.dispose();
    _nameController.dispose();
    _openingController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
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
              label: 'Customer or Shop Name',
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
              textInputAction: TextInputAction.next,
            ),
          ),
        ],
      ),
      if (_hasPhoneError) const SizedBox(height: AppSpacing.sm),
      if (_hasPhoneError) const Text('The phone must be 10 digits starting with 0', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        controller: _addressController,
        inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
        label: 'Address or Town (Optional)',
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.next,
      ),
      const SizedBox(height: AppSpacing.md),
      SegmentedChoice<PriceTier>(labelOf: (PriceTier tier) => '${tier.label} Prices', onSelected: _selectTier, options: PriceTier.values, selected: _tier),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: <Widget>[
          Expanded(child: _moneyField(_limitController, 'Credit Limit (Blank = No Limit)')),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: _isNew ? _moneyField(_openingController, 'Already Owes (Optional)') : const SizedBox.shrink()),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      SheetActions(
        primary: FilledButton(
          onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
          child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text(_isNew ? 'Add Customer' : 'Save Changes', maxLines: 1),
        ),
        secondary: OutlinedButton(onPressed: _isSaving ? null : widget.onCancel, child: const Text('Cancel', maxLines: 1)),
      ),
    ],
  );
}
