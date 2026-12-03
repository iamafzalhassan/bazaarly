import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/profile_text_field.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/shop_fields.dart';
import '../../../models/shop_profile.dart';

class ShopDetailsSection extends StatefulWidget {
  const ShopDetailsSection({super.key, required this.profile, required this.onSave});

  final ShopProfile profile;

  final Future<bool> Function(ShopProfile profile) onSave;

  @override
  State<ShopDetailsSection> createState() => _ShopDetailsSectionState();
}

class _ShopDetailsSectionState extends State<ShopDetailsSection> {
  late final ShopFields _fields = ShopFields(widget.profile);

  bool _isSaving = false;

  bool get _hasPhoneError => _fields.phoneControllers.any((TextEditingController controller) => !Validators.isValidPhone(controller.text));

  bool get _isDirty {
    final ShopProfile current = _fields.toProfile(tradePacks: widget.profile.tradePacks);
    return current.name != widget.profile.name ||
        current.addressLine != widget.profile.addressLine ||
        current.phones.join() != widget.profile.printablePhones.join() ||
        current.invoicePrefix != widget.profile.invoicePrefix ||
        current.deviceId != widget.profile.deviceId;
  }

  bool get _isValid =>
      _fields.nameController.text.trim().isNotEmpty &&
      _fields.cityController.text.trim().isNotEmpty &&
      _fields.phone1Controller.text.trim().isNotEmpty &&
      !_hasPhoneError &&
      _fields.prefixController.text.trim().isNotEmpty &&
      Validators.isValidDeviceId(_fields.deviceIdController.text.toUpperCase());

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    await widget.onSave(_fields.toProfile(tradePacks: widget.profile.tradePacks));
    if (mounted) setState(() => _isSaving = false);
  }

  Widget _field(TextEditingController controller, FocusNode focusNode, String label, {int? maxLength}) => ProfileTextField(controller: controller, focusNode: focusNode, label: label, maxLength: maxLength, onChanged: _refresh);

  Widget _phone(TextEditingController controller, FocusNode focusNode, String label) => ProfileTextField.phone(controller: controller, focusNode: focusNode, label: label, onChanged: _refresh);

  Widget _row(List<Widget> children, {List<int>? flexes}) => Row(
    children: <Widget>[
      for (int index = 0; index < children.length; index++) ...<Widget>[if (index > 0) const SizedBox(width: AppSpacing.md), Expanded(flex: flexes?[index] ?? 1, child: children[index])],
    ],
  );

  @override
  void dispose() {
    _fields.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'SHOP DETAILS'),
      _field(_fields.nameController, _fields.nameFocus, 'Shop Name'),
      const SizedBox(height: AppSpacing.md),
      _row(<Widget>[_field(_fields.numberController, _fields.numberFocus, 'No'), _field(_fields.streetController, _fields.streetFocus, 'Street')], flexes: <int>[1, 2]),
      const SizedBox(height: AppSpacing.md),
      _row(<Widget>[_field(_fields.cityController, _fields.cityFocus, 'City'), _field(_fields.buildingController, _fields.buildingFocus, 'Building (Optional)')]),
      const SizedBox(height: AppSpacing.md),
      _row(<Widget>[
        _phone(_fields.phone1Controller, _fields.phone1Focus, 'Phone 1'),
        _phone(_fields.phone2Controller, _fields.phone2Focus, 'Phone 2 (Optional)'),
        _phone(_fields.phone3Controller, _fields.phone3Focus, 'Phone 3 (Optional)'),
      ]),
      if (_hasPhoneError) const SizedBox(height: AppSpacing.sm),
      if (_hasPhoneError) const Text('Each phone must be 10 digits starting with 0', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
      const SizedBox(height: AppSpacing.md),
      _row(<Widget>[_field(_fields.prefixController, _fields.prefixFocus, 'Bill Prefix'), _field(_fields.deviceIdController, _fields.deviceIdFocus, 'Tablet Letter', maxLength: 1)]),
      const SizedBox(height: AppSpacing.md),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: FilledButton(
            onPressed: _isDirty && _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save Details', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    ],
  );
}
