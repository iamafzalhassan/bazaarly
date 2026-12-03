import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/customer.dart';
import '../../../models/customer_account.dart';
import 'account_tile.dart';
import 'customer_form.dart';

class CustomerPickerSheet extends ConsumerStatefulWidget {
  const CustomerPickerSheet({super.key, this.selectedId, required this.onSelected});

  final String? selectedId;

  final ValueChanged<CustomerAccount?> onSelected;

  @override
  ConsumerState<CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends ConsumerState<CustomerPickerSheet> {
  final TextEditingController _searchController = TextEditingController();

  String? _newId;

  void _refresh(String _) => setState(() {});

  void _pick(CustomerAccount? account) {
    widget.onSelected(account);
    Navigator.of(context).pop();
  }

  void _startNew() => setState(() => _newId = ref.read(customersControllerProvider.notifier).newId());

  Future<void> _create(Customer customer, int openingBalanceCents) async {
    final CustomerAccount account;
    try {
      account = await ref.read(customersControllerProvider.notifier).save(customer, openingBalanceCents: openingBalanceCents);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('${customer.name} could not be saved. Try again.');
      return;
    }
    if (mounted) _pick(account);
  }

  Widget _list(List<CustomerAccount> accounts) {
    final List<CustomerAccount> visible = accounts.where((CustomerAccount account) => !account.customer.isArchived && account.customer.matches(_searchController.text)).toList();
    if (visible.isEmpty) {
      return EmptyState(
        icon: Icons.person_search_outlined,
        message: accounts.isEmpty ? 'Add the shops and people who buy from you regularly.' : 'Nobody matches that search.',
        title: accounts.isEmpty ? 'No customers yet' : 'No matching customers',
      );
    }
    return ListView.separated(
      itemBuilder: (BuildContext context, int index) => AccountTile(account: visible[index], isSelected: visible[index].customer.id == widget.selectedId, onTap: () => _pick(visible[index])),
      itemCount: visible.length,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
    );
  }

  Widget _picker() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: AppTextField(
              autofocus: true,
              controller: _searchController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Search by Name or Phone',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: AppSpacing.actionButtonWidth,
            child: FilledButton.icon(
              icon: const Icon(Icons.add, size: AppSpacing.iconButton),
              label: const Text('New', maxLines: 1),
              onPressed: _startNew,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      SizedBox(
        height: AppSpacing.pickerListHeight,
        child: ref
            .watch(customersControllerProvider)
            .when(
              data: _list,
              error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Customers could not be read from this tablet.', title: 'Something went wrong'),
              loading: () => const Center(child: AppLoader()),
            ),
      ),
      if (widget.selectedId != null) const SizedBox(height: AppSpacing.md),
      if (widget.selectedId != null) OutlinedButton(onPressed: () => _pick(null), child: const Text('Remove Customer from Bill', maxLines: 1)),
    ],
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? newId = _newId;
    return SingleChildScrollView(
      child: SheetFrame(
        title: newId == null ? 'Choose Customer' : 'New Customer',
        children: <Widget>[newId == null ? _picker() : CustomerForm(customerId: newId, onCancel: () => setState(() => _newId = null), onSave: _create)],
      ),
    );
  }
}
