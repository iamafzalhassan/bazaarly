import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/pin_boxes.dart';
import '../../../core/widgets/sheet_frame.dart';

Future<bool> requestManagerApproval(BuildContext context, String reason) async {
  final bool? isApproved = await showModalBottomSheet<bool>(
    builder: (BuildContext context) => ManagerApprovalSheet(reason: reason),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );
  return isApproved ?? false;
}

class ManagerApprovalSheet extends ConsumerStatefulWidget {
  const ManagerApprovalSheet({super.key, required this.reason});

  final String reason;

  @override
  ConsumerState<ManagerApprovalSheet> createState() => _ManagerApprovalSheetState();
}

class _ManagerApprovalSheetState extends ConsumerState<ManagerApprovalSheet> {
  final TextEditingController _controller = TextEditingController();

  bool _hasError = false;
  bool _isChecking = false;

  int _lockSeconds = 0;

  void _clearError(String _) {
    if (_hasError) setState(() => _hasError = false);
  }

  Future<void> _check(String pin) async {
    if (_isChecking) return;
    setState(() => _isChecking = true);
    final bool isApproved = await ref.read(ownerSessionControllerProvider.notifier).approve(pin);
    if (!mounted) return;
    if (isApproved) {
      Navigator.of(context).pop(true);
      return;
    }
    _controller.clear();
    setState(() {
      _hasError = true;
      _isChecking = false;
      _lockSeconds = ref.read(ownerSessionControllerProvider.notifier).lockSecondsLeft;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Manager Approval',
      children: <Widget>[
        Text(widget.reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: PinBoxes(autofocus: true, controller: _controller, enabled: !_isChecking, hasError: _hasError, onChanged: _clearError, onCompleted: (String pin) => unawaited(_check(pin))),
        ),
        if (_isChecking) const SizedBox(height: AppSpacing.md),
        if (_isChecking) const Center(child: AppLoader()),
        if (_lockSeconds > 0) const SizedBox(height: AppSpacing.md),
        if (_lockSeconds > 0) Text('Too many wrong PINs. Try again in $_lockSeconds seconds.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.lg),
      ],
    ),
  );
}
