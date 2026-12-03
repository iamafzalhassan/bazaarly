import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/quote.dart';

class QuoteSheet extends StatefulWidget {
  const QuoteSheet({super.key, required this.defaultLabel, required this.onSave, required this.onPrintOnly});

  final String defaultLabel;

  final Future<bool> Function(String label, int validDays) onSave;

  final VoidCallback onPrintOnly;

  @override
  State<QuoteSheet> createState() => _QuoteSheetState();
}

class _QuoteSheetState extends State<QuoteSheet> {
  late final TextEditingController _labelController = TextEditingController(text: widget.defaultLabel);

  bool _isSaving = false;

  int _validDays = Quote.defaultValidDays;

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onSave(_labelController.text.trim().toUpperCase(), _validDays);
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  void _printOnly() {
    widget.onPrintOnly();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Quotation',
      children: <Widget>[
        AppTextField(
          autofocus: true,
          controller: _labelController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Name for the Quote (Optional)',
          selectAllOnFocus: true,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionHeader(label: 'VALID FOR'),
        SegmentedChoice<int>(labelOf: (int days) => '$days Days', onSelected: (int days) => setState(() => _validDays = days), options: Quote.validDayChoices, selected: _validDays),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: _isSaving ? null : () => unawaited(_save()),
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save Quote', maxLines: 1),
          ),
          secondary: OutlinedButton(onPressed: _isSaving ? null : _printOnly, child: const Text('Print Only', maxLines: 1)),
        ),
      ],
    ),
  );
}
