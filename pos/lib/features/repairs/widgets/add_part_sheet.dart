import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item.dart';

class AddPartSheet extends ConsumerStatefulWidget {
  const AddPartSheet({super.key, required this.jobNumber, required this.onAdd});

  final String jobNumber;

  final Future<bool> Function(Item item, int qtyMilli, int unitPriceCents) onAdd;

  @override
  ConsumerState<AddPartSheet> createState() => _AddPartSheetState();
}

class _AddPartSheetState extends ConsumerState<AddPartSheet> {
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController(text: '1');
  final TextEditingController _searchController = TextEditingController();

  bool _isSaving = false;

  Item? _item;

  bool get _isValid => _item != null && _qtyMilli > 0;

  int get _priceCents => _priceController.text.asCentsOrNull ?? 0;
  int get _qtyMilli => _qtyController.text.asMilliOrNull ?? 0;

  void _refresh(String _) => setState(() {});

  void _pick(Item item) => setState(() {
    _item = item;
    _priceController.text = item.baseUnit.retailCents > 0 ? item.baseUnit.retailCents.asAmount : '';
  });

  Future<void> _save() async {
    final Item? item = _item;
    if (item == null || !_isValid || _isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await widget.onAdd(item, _qtyMilli, _priceCents);
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  Widget _picker(List<CatalogueEntry> entries) {
    final List<CatalogueEntry> visible = entries.where((CatalogueEntry entry) => !entry.item.isArchived && entry.item.matches(_searchController.text)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppTextField(
          autofocus: true,
          controller: _searchController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Search Parts by Name or Code',
          onChanged: _refresh,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.search,
        ),
        const SizedBox(height: AppSpacing.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: AppSpacing.pickerListHeight),
          child: visible.isEmpty
              ? const Text('No matching items. Add the part on the Items screen first.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary)
              : ListView.separated(
                  itemBuilder: (BuildContext context, int index) => TapCard(
                    onTap: () => _pick(visible[index].item),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(visible[index].item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Text('${visible[index].stockMilli.asQuantity} ${visible[index].item.baseUnit.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                      ],
                    ),
                  ),
                  itemCount: visible.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                  shrinkWrap: true,
                ),
        ),
      ],
    );
  }

  Widget _details(Item item) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
          ),
          const SizedBox(width: AppSpacing.md),
          TextButton(
            onPressed: _isSaving ? null : () => setState(() => _item = null),
            child: const Text('Change', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: <Widget>[
          Expanded(
            child: AppTextField(
              autofocus: true,
              controller: _qtyController,
              inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: item.isDecimal ? 3 : 0)],
              keyboardType: TextInputType.numberWithOptions(decimal: item.isDecimal),
              label: 'Used in ${item.baseUnit.name}',
              onChanged: _refresh,
              selectAllOnFocus: true,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppTextField(
              controller: _priceController,
              inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              label: 'Charge per ${item.baseUnit.name}',
              onChanged: _refresh,
              prefixText: 'Rs. ',
              selectAllOnFocus: true,
              textInputAction: TextInputAction.done,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Text('Taken out of shop stock now. Part charge: ${((_qtyMilli * _priceCents + 500) ~/ 1000).asLkr}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
    ],
  );

  @override
  void dispose() {
    _priceController.dispose();
    _qtyController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Item? item = _item;
    return SingleChildScrollView(
      child: SheetFrame(
        title: 'Part Used on ${widget.jobNumber}',
        children: <Widget>[
          if (item == null)
            ref
                .watch(itemsControllerProvider)
                .when(
                  data: _picker,
                  error: (Object error, StackTrace stackTrace) => const Text('Items could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                  loading: () => const Center(child: AppLoader()),
                )
          else
            _details(item),
          const SizedBox(height: AppSpacing.lg),
          SheetActions(
            primary: FilledButton(
              onPressed: _isValid && !_isSaving ? () => unawaited(_save()) : null,
              child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Add Part', maxLines: 1, overflow: TextOverflow.ellipsis),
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
}
