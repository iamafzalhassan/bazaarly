import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/consigned_stock.dart';
import '../../../models/stock_location.dart';
import '../../../models/supplier.dart';

class ReturnConsignmentSheet extends ConsumerStatefulWidget {
  const ReturnConsignmentSheet({super.key, required this.stock, required this.supplier});

  final List<ConsignedStock> stock;

  final Supplier supplier;

  @override
  ConsumerState<ReturnConsignmentSheet> createState() => _ReturnConsignmentSheetState();
}

class _ReturnConsignmentSheetState extends ConsumerState<ReturnConsignmentSheet> {
  late final Map<String, TextEditingController> _controllers = <String, TextEditingController>{for (final ConsignedStock stock in widget.stock) stock.itemId: TextEditingController()};

  bool _isSaving = false;

  StockLocation _location = StockLocation.shop;

  bool get _hasAny => widget.stock.any((ConsignedStock stock) => _qtyMilli(stock) > 0);
  bool get _isOver => widget.stock.any(_isOverFor);
  bool get _isValid => _hasAny && !_isOver;

  void _refresh(String _) => setState(() {});

  Future<void> _save() async {
    if (!_isValid || _isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    final Map<String, int> qtyMilliByItem = <String, int>{
      for (final ConsignedStock stock in widget.stock)
        if (_qtyMilli(stock) > 0) stock.itemId: _qtyMilli(stock),
    };
    try {
      await ref.read(suppliersControllerProvider.notifier).returnConsignment(widget.supplier, location: _location, qtyMilliByItem: qtyMilliByItem);
    } catch (_) {
      if (!mounted) return;
      context.showErrorSnackBar('The return could not be saved. Try again.');
      setState(() => _isSaving = false);
      return;
    }
    unawaited(HapticFeedback.mediumImpact());
    if (!mounted) return;
    context.showSuccessSnackBar('Consignment stock returned to ${widget.supplier.name}');
    Navigator.of(context).pop();
  }

  int _qtyMilli(ConsignedStock stock) => _controllers[stock.itemId]?.text.asMilliOrNull ?? 0;

  bool _isOverFor(ConsignedStock stock) => _qtyMilli(stock) > stock.remainingMilli;

  Widget _row(ConsignedStock stock, CatalogueEntry? entry) {
    final String unitName = entry?.item.baseUnit.name ?? '';
    final bool isDecimal = entry?.item.isDecimal ?? true;
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(stock.itemName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                unitName.isEmpty ? '${stock.remainingMilli.asQuantity} UNSOLD' : '${stock.remainingMilli.asQuantity} $unitName UNSOLD',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _isOverFor(stock) ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: AppTextField(
            controller: _controllers[stock.itemId]!,
            inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: isDecimal ? 3 : 0)],
            keyboardType: TextInputType.numberWithOptions(decimal: isDecimal),
            label: unitName.isEmpty ? 'Return' : 'Return $unitName',
            onChanged: _refresh,
            selectAllOnFocus: true,
            textInputAction: TextInputAction.next,
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<CatalogueEntry> entries = ref.watch(itemsControllerProvider).valueOrNull ?? <CatalogueEntry>[];
    final Set<String> wanted = <String>{for (final ConsignedStock stock in widget.stock) stock.itemId};
    final Map<String, CatalogueEntry> entryById = <String, CatalogueEntry>{
      for (final CatalogueEntry entry in entries)
        if (wanted.contains(entry.item.id)) entry.item.id: entry,
    };
    return SingleChildScrollView(
      child: SheetFrame(
        title: 'Return Consignment',
        children: <Widget>[
          Text('Unsold goods going back to ${widget.supplier.name}. Nothing is added to what you owe.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
          const SizedBox(height: AppSpacing.md),
          SegmentedChoice<StockLocation>(
            labelOf: (StockLocation location) => 'FROM ${location.label.toUpperCase()}',
            onSelected: (StockLocation location) => setState(() => _location = location),
            options: StockLocation.values,
            selected: _location,
          ),
          const SizedBox(height: AppSpacing.md),
          for (int index = 0; index < widget.stock.length; index++) ...<Widget>[if (index > 0) const SizedBox(height: AppSpacing.md), _row(widget.stock[index], entryById[widget.stock[index].itemId])],
          const SizedBox(height: AppSpacing.sm),
          Text(_isOver ? 'You can only return what is still unsold.' : 'Enter how many of each item go back.', maxLines: 1, overflow: TextOverflow.ellipsis, style: _isOver ? AppTextStyles.errorHint : AppTextStyles.listSecondary),
          const SizedBox(height: AppSpacing.lg),
          SheetActions(
            primary: FilledButton(
              onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
              child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save Return', maxLines: 1),
            ),
            secondary: OutlinedButton(onPressed: _isSaving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel', maxLines: 1)),
          ),
        ],
      ),
    );
  }
}
