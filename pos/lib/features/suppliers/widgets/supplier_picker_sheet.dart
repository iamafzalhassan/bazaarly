import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/selectable_tile.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/supplier.dart';
import '../../../models/supplier_account.dart';

class SupplierPickerSheet extends ConsumerStatefulWidget {
  const SupplierPickerSheet({super.key, this.selectedId, required this.onSelected});

  final String? selectedId;

  final ValueChanged<Supplier?> onSelected;

  @override
  ConsumerState<SupplierPickerSheet> createState() => _SupplierPickerSheetState();
}

class _SupplierPickerSheetState extends ConsumerState<SupplierPickerSheet> {
  final TextEditingController _searchController = TextEditingController();

  void _refresh(String _) => setState(() {});

  void _pick(Supplier? supplier) {
    widget.onSelected(supplier);
    Navigator.of(context).pop();
  }

  Widget _list(List<SupplierAccount> accounts) {
    final List<Supplier> visible = accounts.map((SupplierAccount account) => account.supplier).where((Supplier supplier) => !supplier.isArchived && supplier.matches(_searchController.text)).toList();
    if (visible.isEmpty) {
      return EmptyState(
        icon: Icons.local_shipping_outlined,
        message: accounts.isEmpty ? 'Add suppliers on the Suppliers screen to track what you owe them.' : 'Nobody matches that search.',
        title: accounts.isEmpty ? 'No suppliers yet' : 'No matching suppliers',
      );
    }
    return ListView.separated(
      itemBuilder: (BuildContext context, int index) =>
          SelectableTile(isSelected: visible[index].id == widget.selectedId, onTap: () => _pick(visible[index]), subtitle: visible[index].phone.isEmpty ? 'NO PHONE' : visible[index].phone, title: visible[index].name),
      itemCount: visible.length,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Choose Supplier',
      children: <Widget>[
        AppTextField(
          autofocus: true,
          controller: _searchController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          label: 'Search Suppliers',
          onChanged: _refresh,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.search,
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: AppSpacing.pickerListHeight,
          child: ref
              .watch(suppliersControllerProvider)
              .when(
                data: _list,
                error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Suppliers could not be read from this tablet.', title: 'Something went wrong'),
                loading: () => const Center(child: AppLoader()),
              ),
        ),
        if (widget.selectedId != null) const SizedBox(height: AppSpacing.md),
        if (widget.selectedId != null) OutlinedButton(onPressed: () => _pick(null), child: const Text('No Supplier', maxLines: 1)),
      ],
    ),
  );
}
