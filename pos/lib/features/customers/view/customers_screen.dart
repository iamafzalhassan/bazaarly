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
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../models/aging.dart';
import '../../../models/customer.dart';
import '../../../models/customer_account.dart';
import '../../../models/day_closed_exception.dart';
import '../../../models/ledger_entry.dart';
import '../../../models/overdue_account.dart';
import '../../../models/staff_role.dart';
import '../../../models/tender.dart';
import '../../../printing/print_outcome.dart';
import '../widgets/account_tile.dart';
import '../widgets/customer_form.dart';
import '../widgets/ledger_row.dart';
import '../widgets/overdue_reminders_sheet.dart';
import '../widgets/receive_payment_sheet.dart';
import '../widgets/write_off_sheet.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final TextEditingController _searchController = TextEditingController();

  bool _isEditing = false;
  bool _showArchived = false;

  String? _draftId;
  String? _selectedId;

  void _refresh(String _) => setState(() {});

  void _startNew() => setState(() {
    _draftId = ref.read(customersControllerProvider.notifier).newId();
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

  Future<void> _save(Customer customer, int openingBalanceCents) async {
    try {
      await ref.read(customersControllerProvider.notifier).save(customer, openingBalanceCents: openingBalanceCents);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('${customer.name} could not be saved. Try again.');
      return;
    }
    if (!mounted) return;
    context.showSuccessSnackBar('${customer.name} saved');
    _select(customer.id);
  }

  Future<void> _receive(CustomerAccount account) => showModalBottomSheet<void>(
    builder: (BuildContext context) => ReceivePaymentSheet(account: account, onReceive: (Tender tender) => _confirmReceive(account, tender)),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _confirmReceive(CustomerAccount account, Tender tender) async {
    final DateTime receivedAt = DateTime.now();
    final CustomerAccount updated;
    try {
      updated = await ref.read(customersControllerProvider.notifier).receivePayment(account.customer, tender);
    } on DayClosedException catch (error) {
      if (mounted) context.showErrorSnackBar(error.message);
      return false;
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The payment could not be saved. Try again.');
      return false;
    }
    unawaited(HapticFeedback.mediumImpact());
    if (mounted) {
      context.showBriefSnackBar(
        '${tender.amountCents.asLkr} received from ${account.customer.name}',
        action: SnackBarAction(label: 'PRINT RECEIPT', onPressed: () => unawaited(_printReceipt(updated, tender, receivedAt))),
      );
    }
    return true;
  }

  Future<void> _printReceipt(CustomerAccount account, Tender tender, DateTime receivedAt) async {
    final PrintOutcome outcome = await ref.read(customersControllerProvider.notifier).printReceipt(account, tender, receivedAt);
    if (!mounted) return;
    outcome.isSent ? context.showSuccessSnackBar('Receipt sent to the printer') : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<void> _sendStatement(CustomerAccount account, List<LedgerEntry> entries) async {
    final bool isOpened = await ref.read(customersControllerProvider.notifier).sendStatement(account, entries);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Future<void> _printStatement(CustomerAccount account, List<LedgerEntry> entries) async {
    final PrintOutcome outcome = await ref.read(customersControllerProvider.notifier).printStatement(account, entries);
    if (!mounted) return;
    outcome.isSent ? context.showSuccessSnackBar('Statement sent to the printer') : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<void> _writeOff(CustomerAccount account) {
    if (!(ref.read(ownerSessionControllerProvider)?.role.canReach(StaffRole.owner) ?? false)) {
      context.showErrorSnackBar('Only the owner can write off a bad debt. Sign in with the owner PIN.');
      return Future<void>.value();
    }
    return showModalBottomSheet<void>(
      builder: (BuildContext context) => WriteOffSheet(account: account, onWriteOff: (int amountCents, String note) => _confirmWriteOff(account, amountCents, note)),
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      context: context,
      isScrollControlled: true,
    );
  }

  Future<bool> _confirmWriteOff(CustomerAccount account, int amountCents, String note) async {
    try {
      await ref.read(customersControllerProvider.notifier).writeOff(account.customer, amountCents: amountCents, note: note);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The write-off could not be saved. Try again.');
      return false;
    }
    if (mounted) context.showSuccessSnackBar('${amountCents.asLkr} written off for ${account.customer.name}');
    return true;
  }

  Future<void> _openReminders() => showModalBottomSheet<void>(
    builder: (BuildContext context) => OverdueRemindersSheet(loadOverdue: ref.read(customersControllerProvider.notifier).readOverdue, onSend: _sendReminder),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _sendReminder(OverdueAccount overdue) async {
    final bool isOpened = await ref.read(customersControllerProvider.notifier).sendReminder(overdue);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
    return isOpened;
  }

  Widget _listPane(List<CustomerAccount> accounts) {
    final List<CustomerAccount> visible = accounts.where((CustomerAccount account) => account.customer.isArchived == _showArchived && account.customer.matches(_searchController.text)).toList();
    final int owed = accounts.fold(0, (int sum, CustomerAccount account) => sum + (account.balanceCents > 0 ? account.balanceCents : 0));
    return SizedBox(
      width: AppSpacing.listPaneWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaneHeader(
            subtitle: '${owed.asLkr} OWED TO YOU',
            title: 'Customers',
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
          if (owed > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.notifications_active_outlined, size: AppSpacing.iconButton),
                label: const Text('Send Overdue Reminders', maxLines: 1, overflow: TextOverflow.ellipsis),
                onPressed: () => unawaited(_openReminders()),
              ),
            ),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(
                    icon: Icons.people_outline,
                    message: accounts.isEmpty ? 'Add the shops and people who buy on credit or pay by cheque.' : 'Nobody matches that search.',
                    title: accounts.isEmpty ? 'No customers yet' : 'No matching customers',
                  )
                : ListView.separated(
                    itemBuilder: (BuildContext context, int index) => AccountTile(account: visible[index], isSelected: visible[index].customer.id == _selectedId, onTap: () => _select(visible[index].customer.id)),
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

  Widget _formPane({required String customerId, Customer? customer}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(subtitle: customer == null ? 'ADD A CUSTOMER' : customer.name, title: customer == null ? 'New Customer' : 'Edit Customer'),
      Expanded(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
          child: _constrained(CustomerForm(key: ValueKey<String>('form-$customerId'), customer: customer, customerId: customerId, onCancel: _closeForm, onSave: _save)),
        ),
      ),
    ],
  );

  Widget _detailPane(CustomerAccount account) {
    final AsyncValue<List<LedgerEntry>> ledger = ref.watch(ledgerProvider(account.customer.id));
    final List<LedgerEntry> entries = ledger.valueOrNull ?? <LedgerEntry>[];
    final Aging aging = Aging.from(entries, DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(
          subtitle: account.customer.phone.isEmpty ? '${account.customer.tier.label.toUpperCase()} PRICES' : '${account.customer.phone}  ·  ${account.customer.tier.label.toUpperCase()} PRICES',
          title: account.customer.name,
          trailing: SizedBox(
            width: AppSpacing.actionButtonWidth,
            child: OutlinedButton(
              onPressed: () => setState(() => _isEditing = true),
              child: const Text('Edit', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
                sliver: SliverMainAxisGroup(
                  slivers: <Widget>[
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          StatRow(
                            children: <Widget>[
                              StatTile(label: account.balanceCents < 0 ? 'ADVANCE PAID' : 'OWES', value: account.balanceCents.abs().asLkr, valueColor: account.balanceCents > 0 ? AppColors.danger : AppColors.success),
                              StatTile(label: 'CREDIT LIMIT', value: account.customer.hasCreditLimit ? account.customer.creditLimitCents.asLkr : 'No Limit'),
                            ],
                          ),
                          if (account.hasBouncedCheque) const SizedBox(height: AppSpacing.sm),
                          if (account.hasBouncedCheque) const Text('This customer has a bounced cheque. Take cash before giving more credit.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                          const SizedBox(height: AppSpacing.md),
                          StatRow(
                            children: <Widget>[
                              for (int index = 0; index < Aging.labels.length; index++)
                                StatTile(label: Aging.labels[index], value: aging.bucketsCents[index].asAmount, valueColor: index > 0 && aging.bucketsCents[index] > 0 ? AppColors.danger : AppColors.textPrimary),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.print_outlined, size: AppSpacing.iconButton),
                                  label: const Text('Print Statement', maxLines: 1),
                                  onPressed: () => unawaited(_printStatement(account, entries)),
                                ),
                              ),
                              if (account.customer.phone.isNotEmpty) const SizedBox(width: AppSpacing.md),
                              if (account.customer.phone.isNotEmpty)
                                Expanded(
                                  child: OutlinedButton(onPressed: () => unawaited(_sendStatement(account, entries)), child: const Text('WhatsApp', maxLines: 1)),
                                ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: FilledButton(onPressed: () => unawaited(_receive(account)), child: const Text('Receive Payment', maxLines: 1)),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: <Widget>[
                              TextButton(
                                onPressed: () => unawaited(_save(account.customer.withArchived(!account.customer.isArchived), 0)),
                                child: Text(account.customer.isArchived ? 'Bring Back to Active Customers' : 'Archive Customer', maxLines: 1),
                              ),
                              if (account.balanceCents > 0) const SizedBox(width: AppSpacing.md),
                              if (account.balanceCents > 0)
                                TextButton(
                                  onPressed: () => unawaited(_writeOff(account)),
                                  child: const Text('Write Off Bad Debt', maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          const SectionHeader(label: 'ACCOUNT HISTORY'),
                        ],
                      ),
                    ),
                    ledger.when(
                      data: (List<LedgerEntry> rows) => rows.isEmpty
                          ? const SliverToBoxAdapter(
                              child: Text('No credit sales or payments yet.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                            )
                          : SliverList.separated(
                              itemBuilder: (BuildContext context, int index) => LedgerRow(entry: rows[index]),
                              itemCount: rows.length,
                              separatorBuilder: (BuildContext context, int index) => const DottedDivider(color: AppColors.divider),
                            ),
                      error: (Object error, StackTrace stackTrace) => const SliverToBoxAdapter(
                        child: Text('The account history could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                      ),
                      loading: () => const SliverToBoxAdapter(child: Center(child: AppLoader())),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rightPane(List<CustomerAccount> accounts) {
    final String? draftId = _draftId;
    if (draftId != null) return _formPane(customerId: draftId);
    final CustomerAccount? selected = accounts.where((CustomerAccount account) => account.customer.id == _selectedId).firstOrNull;
    if (selected == null) return const EmptyState(icon: Icons.touch_app_outlined, message: 'Pick a customer on the left to see what they owe and take a payment.', title: 'No customer selected');
    if (_isEditing) return _formPane(customer: selected.customer, customerId: selected.customer.id);
    return _detailPane(selected);
  }

  Widget _constrained(Widget child) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      child: child,
    ),
  );

  Widget _layout(List<CustomerAccount> accounts) => Row(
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
      .watch(customersControllerProvider)
      .when(
        data: _layout,
        error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Customers could not be read from this tablet.', title: 'Something went wrong'),
        loading: () => const Center(child: AppLoader()),
      );
}
