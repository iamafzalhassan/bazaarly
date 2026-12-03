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
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/pin_boxes.dart';
import '../../../core/widgets/sheet_frame.dart';

class OwnerGate extends StatefulWidget {
  const OwnerGate({super.key, required this.subtitle, required this.title, required this.onRecover, required this.onSubmit, required this.lockSecondsLeft});

  final String subtitle;
  final String title;

  final Future<bool> Function(String code, String newPin) onRecover;
  final Future<bool> Function(String pin) onSubmit;

  final int Function() lockSecondsLeft;

  @override
  State<OwnerGate> createState() => _OwnerGateState();
}

class _OwnerGateState extends State<OwnerGate> {
  final TextEditingController _controller = TextEditingController();

  bool _hasError = false;
  bool _isSubmitting = false;

  int _lockRemaining = 0;

  Timer? _lockTimer;

  bool get _isLocked => _lockRemaining > 0;

  Future<void> _submit(String value) async {
    if (_isSubmitting || _isLocked) return;
    setState(() => _isSubmitting = true);
    final bool isValid = await widget.onSubmit(value);
    if (!mounted || isValid) return;
    _controller.clear();
    unawaited(HapticFeedback.heavyImpact());
    final int seconds = widget.lockSecondsLeft();
    setState(() {
      _isSubmitting = false;
      _hasError = seconds == 0;
    });
    if (seconds > 0) _startLock(seconds);
  }

  void _startLock(int seconds) {
    _lockTimer?.cancel();
    setState(() => _lockRemaining = seconds);
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) return;
      setState(() => _lockRemaining = widget.lockSecondsLeft());
      if (_lockRemaining <= 0) timer.cancel();
    });
  }

  void _clearError(String _) {
    if (_hasError) setState(() => _hasError = false);
  }

  Future<void> _recover() => showModalBottomSheet<void>(
    builder: (BuildContext context) => _RecoverySheet(onRecover: widget.onRecover),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  @override
  void initState() {
    super.initState();
    final int seconds = widget.lockSecondsLeft();
    if (seconds > 0) WidgetsBinding.instance.addPostFrameCallback((Duration _) => mounted ? _startLock(seconds) : null);
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(subtitle: widget.subtitle, title: widget.title),
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AppColors.surfaceField, shape: BoxShape.circle),
                  height: AppSpacing.emptyStateIcon,
                  width: AppSpacing.emptyStateIcon,
                  child: const Icon(Icons.lock_outline, color: AppColors.textTertiary, size: AppSpacing.iconEmptyState),
                ),
                const SizedBox(height: AppSpacing.lg),
                const Text('Enter your PIN', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.lg),
                PinBoxes(autofocus: true, controller: _controller, enabled: !_isLocked && !_isSubmitting, hasError: _hasError, onChanged: _clearError, onCompleted: (String value) => unawaited(_submit(value))),
                if (_isSubmitting) const SizedBox(height: AppSpacing.md),
                if (_isSubmitting) const AppLoader(),
                if (_isLocked) const SizedBox(height: AppSpacing.md),
                if (_isLocked) Text('Too many wrong PINs. Try again in $_lockRemaining seconds.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                const SizedBox(height: AppSpacing.lg),
                TextButton(onPressed: () => unawaited(_recover()), child: const Text('Forgot PIN? Use Recovery Code', maxLines: 1)),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class _RecoverySheet extends StatefulWidget {
  const _RecoverySheet({required this.onRecover});

  final Future<bool> Function(String code, String newPin) onRecover;

  @override
  State<_RecoverySheet> createState() => _RecoverySheetState();
}

class _RecoverySheetState extends State<_RecoverySheet> {
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();

  bool _hasError = false;
  bool _isSaving = false;

  bool get _isValid => _codeController.text.trim().isNotEmpty && Validators.isValidPin(_pinController.text);

  void _refresh(String _) => setState(() => _hasError = false);

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isReset = await widget.onRecover(_codeController.text, _pinController.text);
    if (!mounted) return;
    if (isReset) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _hasError = true;
      _isSaving = false;
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Reset the Owner PIN',
      children: <Widget>[
        AppTextField(
          autofocus: true,
          controller: _codeController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Recovery Code from Setup',
          onChanged: _refresh,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text('NEW PIN', maxLines: 1, style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: PinBoxes(autofocus: false, controller: _pinController, hasError: false, onChanged: _refresh, onCompleted: _refresh),
        ),
        if (_hasError) const SizedBox(height: AppSpacing.md),
        if (_hasError) const Text('That recovery code is not right, or too many tries. Wait and try again.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Reset PIN', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    ),
  );
}
