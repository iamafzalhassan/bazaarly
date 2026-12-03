import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/pin_boxes.dart';
import '../../../core/widgets/sheet_frame.dart';

class ChangePinSheet extends StatefulWidget {
  const ChangePinSheet({super.key, required this.onChange});

  final Future<bool> Function(String currentPin, String newPin) onChange;

  @override
  State<ChangePinSheet> createState() => _ChangePinSheetState();
}

class _ChangePinSheetState extends State<ChangePinSheet> {
  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _newController = TextEditingController();

  bool _hasError = false;
  bool _isSaving = false;

  bool get _isValid => Validators.isValidPin(_currentController.text) && Validators.isValidPin(_newController.text);

  void _refresh(String _) => setState(() => _hasError = false);

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isChanged = await widget.onChange(_currentController.text, _newController.text);
    if (!mounted) return;
    if (isChanged) {
      Navigator.of(context).pop();
      return;
    }
    _currentController.clear();
    setState(() {
      _hasError = true;
      _isSaving = false;
    });
  }

  Widget _pin(String label, TextEditingController controller, {required bool autofocus, required bool hasError}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
      const SizedBox(height: AppSpacing.sm),
      PinBoxes(autofocus: autofocus, controller: controller, hasError: hasError, onChanged: _refresh, onCompleted: _refresh),
    ],
  );

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Change the Owner PIN',
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: _pin('CURRENT PIN', _currentController, autofocus: true, hasError: _hasError)),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _pin('NEW PIN', _newController, autofocus: false, hasError: false)),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Change PIN', maxLines: 1, overflow: TextOverflow.ellipsis),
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
