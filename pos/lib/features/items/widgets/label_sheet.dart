import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../escpos/label_builder.dart';
import '../../../models/item.dart';
import '../../../models/item_unit.dart';
import '../../../printing/label_printer.dart';
import '../../../printing/print_outcome.dart';

class LabelSheet extends ConsumerStatefulWidget {
  const LabelSheet({super.key, required this.items});

  final List<Item> items;

  @override
  ConsumerState<LabelSheet> createState() => _LabelSheetState();
}

class _LabelSheetState extends ConsumerState<LabelSheet> {
  static const int _maxCopies = 99;

  bool _isBusy = false;

  int _copies = 1;
  int _unitIndex = 0;

  late List<Item> _items = widget.items;

  bool get _isSingle => _items.length == 1;

  int get _missingCount => _items.length - _printable.length;

  List<Item> get _printable => _items.where((Item item) => LabelBuilder.barcodeData(item.code).isNotEmpty).toList();

  List<ItemLabel> get _labels => <ItemLabel>[for (final Item item in _printable) ItemLabel(priceCents: _unitOf(item).retailCents, code: item.code, name: item.name, unitName: _unitOf(item).name)];

  ItemUnit _unitOf(Item item) => _isSingle && _unitIndex < item.units.length ? item.units[_unitIndex] : item.baseUnit;

  void _setCopies(int copies) => setState(() => _copies = copies.clamp(1, _maxCopies));

  Future<void> _generateCodes() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final List<Item> coded = await ref.read(itemsControllerProvider.notifier).assignCodes(_items);
      if (mounted) setState(() => _items = coded);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The codes could not be saved. Try again.');
    }
    if (mounted) setState(() => _isBusy = false);
  }

  Future<void> _print() async {
    final List<ItemLabel> labels = _labels;
    if (labels.isEmpty || _isBusy) return;
    setState(() => _isBusy = true);
    final int copies = _isSingle ? _copies : 1;
    final PrintOutcome outcome = await ref.read(itemsControllerProvider.notifier).printLabels(labels, copies: copies);
    if (!mounted) return;
    final String message = outcome.labelMessage(labels.length * copies);
    if (!outcome.isSent) {
      context.showErrorSnackBar(message);
      setState(() => _isBusy = false);
      return;
    }
    context.showSuccessSnackBar(message);
    Navigator.of(context).pop();
  }

  Widget _copiesRow() => Row(
    children: <Widget>[
      const Expanded(
        child: Text('Copies', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
      ),
      IconButton.outlined(
        icon: const Icon(Icons.remove, size: AppSpacing.iconButton),
        onPressed: _copies > 1 ? () => _setCopies(_copies - 1) : null,
      ),
      SizedBox(
        width: AppSpacing.touchTarget,
        child: Text('$_copies', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.center),
      ),
      IconButton.outlined(
        icon: const Icon(Icons.add, size: AppSpacing.iconButton),
        onPressed: _copies < _maxCopies ? () => _setCopies(_copies + 1) : null,
      ),
    ],
  );

  Widget _missingCodes() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(_isSingle ? 'This item has no code yet, so a barcode cannot be printed.' : '$_missingCount of these items have no code and will be skipped.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
      const SizedBox(height: AppSpacing.sm),
      OutlinedButton(onPressed: _isBusy ? null : () => unawaited(_generateCodes()), child: Text(_isSingle ? 'Generate a Code' : 'Generate Codes for $_missingCount Items', maxLines: 1)),
      const SizedBox(height: AppSpacing.lg),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final Item first = _items.first;
    return SingleChildScrollView(
      child: SheetFrame(
        title: _isSingle ? 'Print Labels' : 'Print Labels for ${_items.length} Items',
        children: <Widget>[
          if (_isSingle) Text(first.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
          if (_isSingle) const SizedBox(height: AppSpacing.xxs),
          Text(
            _isSingle ? '${first.code.isEmpty ? 'NO CODE' : first.code}  ·  ${_unitOf(first).retailCents.asLkr} / ${_unitOf(first).name}' : 'One label for each item, priced per its base unit.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.listSecondary,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_isSingle && first.units.length > 1) ...<Widget>[
            SegmentedChoice<int>(
              labelOf: (int index) => first.units[index].name,
              onSelected: (int index) => setState(() => _unitIndex = index),
              options: <int>[for (int index = 0; index < first.units.length; index++) index],
              selected: _unitIndex,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (_isSingle) ...<Widget>[_copiesRow(), const SizedBox(height: AppSpacing.lg)],
          if (_missingCount > 0) _missingCodes(),
          SheetActions(
            primary: FilledButton(
              onPressed: _printable.isNotEmpty && !_isBusy ? () => unawaited(_print()) : null,
              child: _isBusy ? const AppLoader(color: AppColors.textSecondary) : const Text('Print', maxLines: 1),
            ),
            secondary: OutlinedButton(onPressed: _isBusy ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
          ),
        ],
      ),
    );
  }
}
