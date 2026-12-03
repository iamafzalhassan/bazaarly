import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/pin_boxes.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/staff_member.dart';
import '../../../models/staff_role.dart';

class StaffSheet extends StatefulWidget {
  const StaffSheet({super.key, required this.staffId, this.member, required this.onSave});

  final String staffId;

  final StaffMember? member;

  final Future<String?> Function(StaffMember member, String? pin) onSave;

  @override
  State<StaffSheet> createState() => _StaffSheetState();
}

class _StaffSheetState extends State<StaffSheet> {
  static const List<StaffRole> _roles = <StaffRole>[StaffRole.cashier, StaffRole.manager];

  late final TextEditingController _nameController = TextEditingController(text: widget.member?.name ?? '');
  late final TextEditingController _pinController = TextEditingController();

  late bool _isActive = widget.member?.isActive ?? true;
  bool _isSaving = false;

  late StaffRole _role = widget.member?.role ?? StaffRole.cashier;

  String? _problem;

  bool get _isNew => widget.member == null;
  bool get _isValid => _nameController.text.trim().isNotEmpty && (_isNew ? Validators.isValidPin(_pinController.text) : _pinController.text.isEmpty || Validators.isValidPin(_pinController.text));

  void _refresh(String _) => setState(() => _problem = null);

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final StaffMember member = StaffMember(isActive: _isActive, id: widget.staffId, name: _nameController.text.trim().toUpperCase(), role: _role);
    final String? problem = await widget.onSave(member, _pinController.text.isEmpty ? null : _pinController.text);
    if (!mounted) return;
    if (problem == null) {
      Navigator.of(context).pop();
      return;
    }
    _pinController.clear();
    setState(() {
      _isSaving = false;
      _problem = problem;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: _isNew ? 'Add Staff' : 'Edit ${widget.member!.name}',
      children: <Widget>[
        AppTextField(
          autofocus: _isNew,
          controller: _nameController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Name',
          onChanged: _refresh,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: AppSpacing.md),
        SegmentedChoice<StaffRole>(labelOf: (StaffRole role) => role.label, onSelected: (StaffRole role) => setState(() => _role = role), options: _roles, selected: _role),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _role == StaffRole.manager ? 'Managers can bill, take returns and payments, and change items and stock.' : 'Cashiers use the counter and repairs. Discounts and selling below price need a manager PIN.',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.listSecondary,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(_isNew ? 'THEIR 4-DIGIT PIN' : 'NEW PIN (LEAVE EMPTY TO KEEP)', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: PinBoxes(autofocus: false, controller: _pinController, hasError: _problem != null, onChanged: _refresh, onCompleted: _refresh),
        ),
        if (_problem != null) const SizedBox(height: AppSpacing.sm),
        if (_problem != null) Text(_problem!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
        if (!_isNew) const SizedBox(height: AppSpacing.md),
        if (!_isNew) SegmentedChoice<bool>(labelOf: (bool isActive) => isActive ? 'Can Sign In' : 'Blocked', onSelected: (bool value) => setState(() => _isActive = value), options: const <bool>[true, false], selected: _isActive),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text(_isNew ? 'Add Staff' : 'Save', maxLines: 1, overflow: TextOverflow.ellipsis),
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
