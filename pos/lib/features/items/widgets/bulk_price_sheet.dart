import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';

class BulkPriceSheet extends StatefulWidget {
  const BulkPriceSheet({super.key, required this.itemCount, required this.onApply});

  final int itemCount;

  final Future<bool> Function(int basisPoints) onApply;

  @override
  State<BulkPriceSheet> createState() => _BulkPriceSheetState();
}

class _BulkPriceSheetState extends State<BulkPriceSheet> {
  static const int _basisPerPercent = 100;
  static const int _basisPerWhole = 10000;

  final TextEditingController _percentController = TextEditingController();

  bool _isRaise = true;
  bool _isSaving = false;

  bool get _isTooLow => _basisPoints <= -_basisPerWhole;
  bool get _isValid => _basisPoints != 0 && !_isTooLow;

  int get _basisPoints {
    final double percent = double.tryParse(_percentController.text.trim()) ?? 0;
    return (percent * _basisPerPercent).round() * (_isRaise ? 1 : -1);
  }

  void _refresh(String _) => setState(() {});

  Future<void> _apply() async {
    if (!_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onApply(_basisPoints);
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  @override
  void dispose() {
    _percentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Change Prices for ${widget.itemCount} Items',
      children: <Widget>[
        SegmentedChoice<bool>(labelOf: (bool isRaise) => isRaise ? 'Raise' : 'Lower', onSelected: (bool value) => setState(() => _isRaise = value), options: const <bool>[true, false], selected: _isRaise),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          autofocus: true,
          controller: _percentController,
          inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          label: 'By What Percent',
          onChanged: _refresh,
          onSubmitted: (String _) => unawaited(_apply()),
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: AppSpacing.sm),
        _isTooLow
            ? const Text('Prices cannot be lowered by 100% or more.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint)
            : const Text('Retail, wholesale and lowest prices of every unit change, rounded to the nearest rupee. Cost prices stay the same.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isValid && !_isSaving ? () => unawaited(_apply()) : null,
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Change Prices', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
        ),
      ],
    ),
  );
}
