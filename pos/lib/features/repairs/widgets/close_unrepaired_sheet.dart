import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/repair_job.dart';
import '../../../models/repair_status.dart';

class CloseUnrepairedSheet extends StatefulWidget {
  const CloseUnrepairedSheet({super.key, required this.onClose, required this.job});

  final Future<bool> Function(RepairStatus status, int keptCents) onClose;

  final RepairJob job;

  @override
  State<CloseUnrepairedSheet> createState() => _CloseUnrepairedSheetState();
}

class _CloseUnrepairedSheetState extends State<CloseUnrepairedSheet> {
  final TextEditingController _keptController = TextEditingController();

  bool _isSaving = false;

  RepairStatus _status = RepairStatus.returnedUnrepaired;

  int get _keptCents => _keptController.text.asCentsOrNull ?? 0;

  String get _outcome {
    final int difference = _keptCents - widget.job.advanceCents;
    if (difference < 0) return 'Give back ${(-difference).asLkr} in cash from the drawer.';
    if (difference > 0) return '${difference.asLkr} goes to the counter bill as a checking charge.';
    return widget.job.advanceCents > 0 ? 'The advance is kept as the checking charge. Nothing to give back.' : 'Nothing to pay or give back.';
  }

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onClose(_status, _keptCents);
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  @override
  void dispose() {
    _keptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Close ${widget.job.number} Without Repair',
      children: <Widget>[
        SegmentedChoice<RepairStatus>(
          labelOf: (RepairStatus status) => status == RepairStatus.cancelled ? 'Customer Cancelled' : 'Could Not Repair',
          onSelected: (RepairStatus status) => setState(() => _status = status),
          options: const <RepairStatus>[RepairStatus.cancelled, RepairStatus.returnedUnrepaired],
          selected: _status,
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          controller: _keptController,
          inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          label: 'Checking Charge to Keep (Optional)',
          onChanged: _refresh,
          prefixText: 'Rs. ',
          selectAllOnFocus: true,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('$_outcome Any parts used go back into shop stock.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isSaving ? null : () => unawaited(_save()),
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text('Mark ${_status.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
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
