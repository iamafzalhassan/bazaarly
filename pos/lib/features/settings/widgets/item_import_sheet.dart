import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../models/item_import.dart';

class ItemImportSheet extends StatefulWidget {
  const ItemImportSheet({super.key, required this.onImport, required this.plan});

  final Future<bool> Function() onImport;

  final ItemImportPlan plan;

  @override
  State<ItemImportSheet> createState() => _ItemImportSheetState();
}

class _ItemImportSheetState extends State<ItemImportSheet> {
  bool _isSaving = false;

  Future<void> _import() async {
    if (_isSaving || widget.plan.isEmpty) return;
    setState(() => _isSaving = true);
    final bool isImported = await widget.onImport();
    if (!mounted) return;
    if (isImported) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  Widget _errorRow(ItemImportError error) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text('LINE ${error.line}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Text(error.message, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ItemImportPlan plan = widget.plan;
    return SheetFrame(
      title: 'Import Items',
      children: <Widget>[
        StatRow(
          children: <Widget>[
            StatTile(label: 'NEW ITEMS', value: '${plan.newCount}'),
            StatTile(label: 'UPDATED ITEMS', value: '${plan.updatedCount}'),
            StatTile(label: 'ROWS WITH ERRORS', value: '${plan.errors.length}', valueColor: plan.errors.isEmpty ? AppColors.textPrimary : AppColors.danger),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const Text('Items are matched by code, or by name when there is no code. A STOCK value sets the shop stock to that count.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        if (plan.errors.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          const Text('THESE ROWS ARE SKIPPED', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
          const SizedBox(height: AppSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: AppSpacing.pickerListHeight),
            child: ListView.separated(
              itemBuilder: (BuildContext context, int index) => _errorRow(plan.errors[index]),
              itemCount: plan.errors.length,
              separatorBuilder: (BuildContext context, int index) => const DottedDivider(color: AppColors.divider),
              shrinkWrap: true,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: plan.isEmpty || _isSaving ? null : () => unawaited(_import()),
            child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : Text('Import ${plan.rows.length} Items', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          secondary: OutlinedButton(
            onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    );
  }
}
