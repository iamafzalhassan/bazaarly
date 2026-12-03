import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/section_header.dart';
import '../../../models/backup_file.dart';
import '../../../models/item_import.dart';
import '../controller/data_controller.dart';
import 'item_import_sheet.dart';

class DataSection extends ConsumerStatefulWidget {
  const DataSection({super.key});

  @override
  ConsumerState<DataSection> createState() => _DataSectionState();
}

class _DataSectionState extends ConsumerState<DataSection> {
  static final DateFormat _timeFormat = DateFormat('dd MMM yyyy h:mm a');

  DataController get _data => ref.read(dataControllerProvider.notifier);

  Future<void> _exportBackup() async {
    final String? path = await ref.read(cloudControllerProvider.notifier).exportData();
    _showSaved(path, 'The backup file could not be saved.');
  }

  Future<void> _restoreBackup() async {
    final BackupFile? backup;
    try {
      backup = await _data.pickBackup();
    } catch (_) {
      if (mounted) context.showErrorSnackBar('This is not a Bazaarly backup file.');
      return;
    }
    if (backup == null || !mounted) return;
    final bool? isConfirmed = await showDialog<bool>(builder: (BuildContext context) => _confirmDialog(backup!), context: context);
    if (isConfirmed != true) return;
    try {
      await _data.restore(backup);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The backup could not be restored. Nothing on this tablet was changed.');
      return;
    }
    if (mounted) context.showSuccessSnackBar('Backup restored. ${backup.rowCount} records loaded.');
  }

  Future<void> _importItems() async {
    final ItemImportPlan? plan;
    try {
      plan = await _data.pickItemsCsv();
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The CSV file could not be read.');
      return;
    }
    if (plan == null || !mounted) return;
    if (plan.isEmpty && plan.errors.isEmpty) {
      context.showErrorSnackBar('There are no items in this file.');
      return;
    }
    await showModalBottomSheet<void>(
      builder: (BuildContext context) => ItemImportSheet(onImport: () => _confirmImport(plan!), plan: plan!),
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      context: context,
      isScrollControlled: true,
    );
  }

  Future<bool> _confirmImport(ItemImportPlan plan) async {
    try {
      await _data.importItems(plan);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('Some items could not be saved. Check Items and try again.');
      return false;
    }
    if (mounted) context.showSuccessSnackBar('${plan.newCount} items added, ${plan.updatedCount} updated');
    return true;
  }

  Future<void> _exportItems() async {
    final String? path = await _data.exportItemsCsv();
    _showSaved(path, 'The items file could not be saved.');
  }

  void _showSaved(String? path, String failure) {
    if (!mounted) return;
    path == null ? context.showErrorSnackBar(failure) : context.showSuccessSnackBar('Saved to $path');
  }

  Widget _confirmDialog(BackupFile backup) {
    final DateTime? exportedAt = backup.exportedAt;
    return ConfirmDialog(
      cancelLabel: 'Keep My Data',
      confirmLabel: 'Restore Backup',
      isDanger: true,
      title: 'Restore this backup?',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text('THIS REPLACES ALL DATA ON THIS TABLET.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
          const SizedBox(height: AppSpacing.sm),
          Text(exportedAt == null ? 'SAVED AT AN UNKNOWN TIME' : 'SAVED ${_timeFormat.format(exportedAt.toLocal()).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
          const SizedBox(height: AppSpacing.md),
          for (final MapEntry<String, int> entry in _data.backupSummary(backup).entries) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(entry.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                ),
                const SizedBox(width: AppSpacing.md),
                Text('${entry.value}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'If cloud sync is on, restored records are copied to the cloud and the other tablets are merged back in. Nothing is deleted from the cloud.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.listSecondary,
          ),
        ],
      ),
    );
  }

  Widget _button(String label, IconData icon, Future<void> Function() onPressed, {required bool isEnabled}) => OutlinedButton.icon(
    icon: Icon(icon, size: AppSpacing.iconButton),
    label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    onPressed: isEnabled ? () => unawaited(onPressed()) : null,
  );

  @override
  Widget build(BuildContext context) {
    final bool isWorking = ref.watch(dataControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionHeader(label: 'BACKUP FILES AND ITEM LISTS'),
        const Text(
          'Backup and item files are saved in Downloads, in the Bazaarly folder. The item CSV columns are NAME, CODE, UNIT, RETAIL, WHOLESALE, COST, STOCK, REORDER, DECIMAL, VAT EXEMPT and TRACK SERIALS.',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.listSecondary,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(child: _button('Save Backup', Icons.download_outlined, _exportBackup, isEnabled: !isWorking)),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _button('Restore Backup', Icons.restore_outlined, _restoreBackup, isEnabled: !isWorking)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(child: _button('Import Items (CSV)', Icons.upload_file_outlined, _importItems, isEnabled: !isWorking)),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _button('Export Items (CSV)', Icons.file_download_outlined, _exportItems, isEnabled: !isWorking)),
          ],
        ),
        if (isWorking) ...<Widget>[const SizedBox(height: AppSpacing.md), const Center(child: AppLoader())],
      ],
    );
  }
}
