import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/consigned_stock.dart';
import '../../../models/day_closed_exception.dart';
import '../../../models/ledger_entry.dart';
import '../../../models/purchase.dart';
import '../../../models/purchase_order.dart';
import '../../../models/supplier.dart';
import '../../../models/supplier_account.dart';
import '../../../models/tender.dart';
import '../../customers/widgets/ledger_row.dart';
import '../providers/purchasing_providers.dart';
import '../widgets/consignment_statement_sheet.dart';
import '../widgets/pay_supplier_sheet.dart';
import '../widgets/purchase_lines_sheet.dart';
import '../widgets/purchase_order_sheet.dart';
import '../widgets/return_consignment_sheet.dart';
import '../widgets/supplier_form.dart';
import 'purchase_mode.dart';
import 'purchase_screen.dart';

class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yy');

  final TextEditingController _searchController = TextEditingController();

  bool _isEditing = false;
  bool _showArchived = false;

  String? _draftId;
  String? _selectedId;

  void _refresh(String _) => setState(() {});

  void _startNew() => setState(() {
    _draftId = ref.read(suppliersControllerProvider.notifier).newId();
    _isEditing = false;
    _selectedId = null;
  });

  void _select(String id) => setState(() {
    _draftId = null;
    _isEditing = false;
    _selectedId = id;
  });

  void _closeForm() => setState(() {
    _draftId = null;
    _isEditing = false;
  });

  Future<void> _save(Supplier supplier, int openingBalanceCents) async {
    try {
      await ref.read(suppliersControllerProvider.notifier).save(supplier, openingBalanceCents: openingBalanceCents);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('${supplier.name} could not be saved. Try again.');
      return;
    }
    if (!mounted) return;
    context.showSuccessSnackBar('${supplier.name} saved');
    _select(supplier.id);
  }

  Future<void> _pay(SupplierAccount account, {bool isBill = false}) => showModalBottomSheet<void>(
    builder: (BuildContext context) => PaySupplierSheet(
      account: account,
      isBill: isBill,
      onPay: (int amountCents, String note, Tender? cheque) => _confirmPay(account, amountCents, note, cheque: cheque, isBill: isBill),
    ),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _confirmPay(SupplierAccount account, int amountCents, String note, {Tender? cheque, required bool isBill}) async {
    try {
      isBill
          ? await ref.read(suppliersControllerProvider.notifier).addOwed(account.supplier, amountCents: amountCents, note: note)
          : await ref.read(suppliersControllerProvider.notifier).pay(account.supplier, amountCents: amountCents, cheque: cheque, note: note);
    } on DayClosedException catch (error) {
      if (mounted) context.showErrorSnackBar(error.message);
      return false;
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The payment could not be saved. Try again.');
      return false;
    }
    unawaited(HapticFeedback.mediumImpact());
    if (mounted) context.showSuccessSnackBar(isBill ? '${amountCents.asLkr} added to what you owe ${account.supplier.name}' : '${amountCents.asLkr} paid to ${account.supplier.name}');
    return true;
  }

  Future<void> _openPurchase(Supplier supplier, {PurchaseMode mode = PurchaseMode.invoice, PurchaseOrder? order}) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext context) => PurchaseScreen(mode: mode, order: order, supplier: supplier),
    ),
  );

  Future<void> _showStatement(Supplier supplier) => showModalBottomSheet<void>(
    builder: (BuildContext context) => ConsignmentStatementSheet(supplier: supplier),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _showOrder(Supplier supplier, PurchaseOrder order) => showModalBottomSheet<void>(
    builder: (BuildContext sheetContext) => PurchaseOrderSheet(
      onCancelOrder: () => _cancelOrder(sheetContext, supplier, order),
      onReceive: () {
        Navigator.of(sheetContext).pop();
        unawaited(_openPurchase(supplier, order: order));
      },
      onSend: () => _sendOrder(supplier, order),
      order: order,
    ),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _cancelOrder(BuildContext sheetContext, Supplier supplier, PurchaseOrder order) async {
    try {
      await ref.read(suppliersControllerProvider.notifier).cancelOrder(supplier, order);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('${order.number} could not be cancelled. Try again.');
      return;
    }
    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
    if (mounted) context.showSuccessSnackBar('${order.number} cancelled');
  }

  Future<void> _sendOrder(Supplier supplier, PurchaseOrder order) async {
    if (supplier.phone.isEmpty) {
      context.showErrorSnackBar('Add a phone number for ${supplier.name} to send orders on WhatsApp.');
      return;
    }
    final bool isOpened = await ref.read(suppliersControllerProvider.notifier).sendOrder(supplier, order);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Widget _orderTile(Supplier supplier, PurchaseOrder order) => TapCard(
    onTap: () => unawaited(_showOrder(supplier, order)),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text(_dateFormat.format(order.createdAt).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(order.number, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${order.lines.length} ${order.lines.length == 1 ? 'LINE' : 'LINES'}  ·  ${order.status.label.toUpperCase()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: order.isOpen ? AppTextStyles.listSecondary.copyWith(color: AppColors.warning) : AppTextStyles.listSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(order.totalCents > 0 ? order.totalCents.asLkr : '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  Future<void> _returnConsignment(Supplier supplier, List<ConsignedStock> stock) => showModalBottomSheet<void>(
    builder: (BuildContext context) => ReturnConsignmentSheet(stock: stock, supplier: supplier),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _showPurchase(Supplier supplier, Purchase purchase) => showModalBottomSheet<void>(
    builder: (BuildContext context) => PurchaseLinesSheet(supplierName: supplier.name, purchase: purchase),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Widget _purchaseTile(Supplier supplier, Purchase purchase) => TapCard(
    onTap: () => unawaited(_showPurchase(supplier, purchase)),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text(_dateFormat.format(purchase.createdAt).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(purchase.invoiceNo.isEmpty ? (purchase.isDebitNote ? 'NO DEBIT NOTE NUMBER' : 'NO INVOICE NUMBER') : purchase.invoiceNo, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${purchase.lineCount} ${purchase.lineCount == 1 ? 'LINE' : 'LINES'}${purchase.isConsignment ? '  ·  ON CONSIGNMENT' : ''}${purchase.isDebitNote ? '  ·  SENT BACK' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.listSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(
            purchase.isDebitNote ? '-${purchase.totalCents.asAmount}' : purchase.totalCents.asLkr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.amount.copyWith(color: purchase.isDebitNote ? AppColors.success : AppColors.textPrimary),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  Widget _tile(SupplierAccount account) => TapCard(
    onTap: () => _select(account.supplier.id),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(account.supplier.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(account.supplier.phone.isEmpty ? 'NO PHONE' : account.supplier.phone, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(
            account.balanceCents.asLkr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.amount.copyWith(color: account.balanceCents > 0 ? AppColors.danger : AppColors.textPrimary),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  Widget _listPane(List<SupplierAccount> accounts) {
    final List<SupplierAccount> visible = accounts.where((SupplierAccount account) => account.supplier.isArchived == _showArchived && account.supplier.matches(_searchController.text)).toList();
    final int owed = accounts.fold(0, (int sum, SupplierAccount account) => sum + (account.balanceCents > 0 ? account.balanceCents : 0));
    return SizedBox(
      width: AppSpacing.listPaneWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaneHeader(
            subtitle: 'YOU OWE ${owed.asLkr}',
            title: 'Suppliers',
            trailing: SizedBox(
              width: AppSpacing.actionButtonWidth,
              child: FilledButton.icon(
                icon: const Icon(Icons.add, size: AppSpacing.iconButton),
                label: const Text('New', maxLines: 1),
                onPressed: _startNew,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
            child: AppTextField(
              controller: _searchController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Search by Name or Phone',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
            child: SegmentedChoice<bool>(labelOf: (bool isArchived) => isArchived ? 'Archived' : 'Active', onSelected: (bool value) => setState(() => _showArchived = value), options: const <bool>[false, true], selected: _showArchived),
          ),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(
                    icon: Icons.local_shipping_outlined,
                    message: accounts.isEmpty ? 'Add the people you buy stock from to track what you owe them.' : 'Nobody matches that search.',
                    title: accounts.isEmpty ? 'No suppliers yet' : 'No matching suppliers',
                  )
                : ListView.separated(
                    itemBuilder: (BuildContext context, int index) => _tile(visible[index]),
                    itemCount: visible.length,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
                    separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _formPane({required String supplierId, Supplier? supplier}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(subtitle: supplier == null ? 'ADD A SUPPLIER' : supplier.name, title: supplier == null ? 'New Supplier' : 'Edit Supplier'),
      Expanded(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
          child: _constrained(SupplierForm(key: ValueKey<String>('form-$supplierId'), onCancel: _closeForm, onSave: _save, supplier: supplier, supplierId: supplierId)),
        ),
      ),
    ],
  );

  Widget _detailPane(SupplierAccount account) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(
        subtitle: account.supplier.phone.isEmpty ? 'SUPPLIER' : account.supplier.phone,
        title: account.supplier.name,
        trailing: SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: () => setState(() => _isEditing = true),
            child: const Text('Edit', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              StatRow(
                children: <Widget>[StatTile(label: 'YOU OWE', value: account.balanceCents.asLkr, valueColor: account.balanceCents > 0 ? AppColors.danger : AppColors.success)],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(onPressed: () => unawaited(_pay(account, isBill: true)), child: const Text('Add Bill', maxLines: 1)),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton(onPressed: () => unawaited(_openPurchase(account.supplier)), child: const Text('New Invoice', maxLines: 1)),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(onPressed: () => unawaited(_pay(account)), child: const Text('Pay Supplier', maxLines: 1)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => unawaited(_openPurchase(account.supplier, mode: PurchaseMode.order)),
                      child: const Text('New Order', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => unawaited(_openPurchase(account.supplier, mode: PurchaseMode.debitNote)),
                      child: const Text('Send Goods Back', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => unawaited(_showStatement(account.supplier)),
                      child: const Text('Consignment Statement', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
              ...?ref
                  .watch(supplierConsignedProvider(account.supplier.id))
                  .whenOrNull(
                    data: (List<ConsignedStock> stock) => stock.isEmpty
                        ? null
                        : <Widget>[
                            const SizedBox(height: AppSpacing.md),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.assignment_return_outlined, size: AppSpacing.iconButton),
                              label: Text('Return Consignment  ·  ${stock.length} ${stock.length == 1 ? 'ITEM' : 'ITEMS'} UNSOLD', maxLines: 1, overflow: TextOverflow.ellipsis),
                              onPressed: () => unawaited(_returnConsignment(account.supplier, stock)),
                            ),
                          ],
                  ),
              const SizedBox(height: AppSpacing.sm),
              const Text('Bought stock adds to what you owe. Consignment stock is added as it sells.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => unawaited(_save(Supplier(isArchived: !account.supplier.isArchived, id: account.supplier.id, name: account.supplier.name, phone: account.supplier.phone), 0)),
                  child: Text(account.supplier.isArchived ? 'Bring Back to Active Suppliers' : 'Archive Supplier', maxLines: 1),
                ),
              ),
              ...?ref
                  .watch(supplierOrdersProvider(account.supplier.id))
                  .whenOrNull(
                    data: (List<PurchaseOrder> orders) => orders.isEmpty
                        ? null
                        : <Widget>[
                            const SizedBox(height: AppSpacing.xl),
                            const SectionHeader(label: 'PURCHASE ORDERS'),
                            for (int index = 0; index < orders.length; index++) ...<Widget>[if (index > 0) const SizedBox(height: AppSpacing.sm), _orderTile(account.supplier, orders[index])],
                          ],
                  ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(label: 'INVOICES AND GOODS SENT BACK'),
              ref
                  .watch(supplierPurchasesProvider(account.supplier.id))
                  .when(
                    data: (List<Purchase> purchases) => purchases.isEmpty
                        ? const Text('No invoices yet. Use New Invoice when goods arrive.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (int index = 0; index < purchases.length; index++) ...<Widget>[if (index > 0) const SizedBox(height: AppSpacing.sm), _purchaseTile(account.supplier, purchases[index])],
                            ],
                          ),
                    error: (Object error, StackTrace stackTrace) => const Text('The invoices could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                    loading: () => const Center(child: AppLoader()),
                  ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(label: 'HISTORY'),
              ref
                  .watch(supplierLedgerProvider(account.supplier.id))
                  .when(
                    data: (List<LedgerEntry> rows) => rows.isEmpty
                        ? const Text('No purchases or payments yet.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (int index = 0; index < rows.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), LedgerRow(entry: rows[index])],
                            ],
                          ),
                    error: (Object error, StackTrace stackTrace) => const Text('The history could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                    loading: () => const Center(child: AppLoader()),
                  ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _rightPane(List<SupplierAccount> accounts) {
    final String? draftId = _draftId;
    if (draftId != null) return _formPane(supplierId: draftId);
    final SupplierAccount? selected = accounts.where((SupplierAccount account) => account.supplier.id == _selectedId).firstOrNull;
    if (selected == null) return const EmptyState(icon: Icons.touch_app_outlined, message: 'Pick a supplier on the left to see what you owe and record a payment.', title: 'No supplier selected');
    if (_isEditing) return _formPane(supplier: selected.supplier, supplierId: selected.supplier.id);
    return _detailPane(selected);
  }

  Widget _constrained(Widget child) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      child: child,
    ),
  );

  Widget _layout(List<SupplierAccount> accounts) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _listPane(accounts),
      const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
      Expanded(child: _rightPane(accounts)),
    ],
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(suppliersControllerProvider)
      .when(
        data: _layout,
        error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Suppliers could not be read from this tablet.', title: 'Something went wrong'),
        loading: () => const Center(child: AppLoader()),
      );
}
