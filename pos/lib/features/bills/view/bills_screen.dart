import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/app_theme.dart';
import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../models/cart_line.dart';
import '../../../models/day_closed_exception.dart';
import '../../../models/payment_method.dart';
import '../../../models/sale.dart';
import '../../../models/sale_summary.dart';
import '../../../models/tax_mode.dart';
import '../../../models/tender.dart';
import '../../../printing/print_outcome.dart';
import '../../counter/view/exchange_screen.dart';
import '../../counter/widgets/cart_line_tile.dart';
import '../../counter/widgets/totals_row.dart';
import '../controller/bills_controller.dart';
import '../widgets/bill_tile.dart';
import '../widgets/return_sheet.dart';
import '../widgets/serial_lookup_sheet.dart';
import 'bill_period.dart';

class BillsScreen extends ConsumerStatefulWidget {
  const BillsScreen({super.key});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy  h:mm a');

  final TextEditingController _searchController = TextEditingController();

  bool _isBusy = false;

  BillPeriod _period = BillPeriod.today;

  String? _selectedId;

  bool get _showsVat => ref.watch(settingsControllerProvider).taxMode.printsTaxInvoice;

  void _refresh(String _) => setState(() {});

  void _select(String id) => setState(() => _selectedId = id);

  Future<void> _print(Sale sale) async {
    final PrintOutcome outcome = await ref.read(billsControllerProvider.notifier).printSale(sale);
    if (!mounted) return;
    outcome.isSent ? context.showSuccessSnackBar('${sale.number} sent to the printer') : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<void> _void(Sale sale) async {
    final bool isConfirmed = await ConfirmDialog.show(
      context,
      cancelLabel: 'Keep Bill',
      confirmLabel: 'Void Bill',
      isDanger: true,
      message: 'Everything still on this bill comes back to stock and the money is refunded. This is recorded and cannot be undone.',
      title: 'Void ${sale.number}?',
    );
    if (!isConfirmed || _isBusy || !mounted) return;
    setState(() => _isBusy = true);
    final Sale? voided;
    try {
      voided = await ref.read(billsControllerProvider.notifier).voidSale(sale);
    } on DayClosedException catch (error) {
      if (mounted) {
        setState(() => _isBusy = false);
        context.showErrorSnackBar(error.message);
      }
      return;
    } catch (_) {
      if (mounted) {
        setState(() => _isBusy = false);
        context.showErrorSnackBar('The bill could not be voided. Try again.');
      }
      return;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (voided == null) {
      context.showBriefSnackBar('Everything on ${sale.number} has already been returned.');
      return;
    }
    context.showSuccessSnackBar('${sale.number} voided. Refund ${voided.totalCents.asLkr}.');
    setState(() => _selectedId = voided!.id);
    unawaited(_print(voided));
  }

  Future<void> _sendWhatsApp(Sale sale) async {
    final bool isOpened = await ref.read(billsControllerProvider.notifier).sendOnWhatsApp(sale);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Future<void> _startReturn(Sale sale) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    final BillsController bills = ref.read(billsControllerProvider.notifier);
    final int creditOwedCents;
    final Map<String, int> returned;
    final Set<String> returnedSerials;
    try {
      creditOwedCents = await bills.creditOwedCents(sale);
      returned = await bills.returnedQuantities(sale.id);
      returnedSerials = await bills.returnedSerials(sale.id);
    } catch (_) {
      if (mounted) {
        setState(() => _isBusy = false);
        context.showErrorSnackBar('The bill could not be read for a return. Try again.');
      }
      return;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    await showModalBottomSheet<void>(
      builder: (BuildContext context) => ReturnSheet(
        creditOwedCents: creditOwedCents,
        onExchange: (List<CartLine> lines) => unawaited(_startExchange(sale, lines)),
        onReturn: (List<CartLine> lines, PaymentMethod method) => _recordReturn(sale, lines, method),
        returned: returned,
        returnedSerials: returnedSerials,
        sale: sale,
      ),
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      context: context,
      isScrollControlled: true,
    );
  }

  Future<void> _startExchange(Sale original, List<CartLine> lines) async {
    final BillsController bills = ref.read(billsControllerProvider.notifier);
    if (bills.isCounterBusy) {
      context.showBriefSnackBar('Charge, hold or clear the bill at the counter before starting an exchange.');
      return;
    }
    try {
      await bills.startExchange(lines: lines, original: original);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The exchange could not be started. Try again.');
      return;
    }
    if (!mounted) return;
    final String? previousSaleId = ref.read(counterControllerProvider).lastSale?.id;
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => const ExchangeScreen()));
    if (!mounted) return;
    final Sale? sale = ref.read(counterControllerProvider).lastSale;
    if (sale != null && sale.id != previousSaleId) _select(sale.id);
  }

  Future<void> _findSerial() => showModalBottomSheet<void>(
    builder: (BuildContext context) => SerialLookupSheet(onOpenBill: _select),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _recordReturn(Sale original, List<CartLine> lines, PaymentMethod method) async {
    final Sale sale;
    try {
      sale = await ref.read(billsControllerProvider.notifier).recordReturn(lines: lines, original: original, refundMethod: method);
    } on DayClosedException catch (error) {
      if (mounted) context.showErrorSnackBar(error.message);
      return false;
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The return could not be saved. Try again.');
      return false;
    }
    unawaited(HapticFeedback.mediumImpact());
    if (!mounted) return true;
    final int creditCents = sale.creditCents;
    final int backCents = sale.totalCents - creditCents;
    context.showSuccessSnackBar(
      creditCents == 0
          ? 'Return ${sale.number} saved. Give back ${sale.totalCents.asLkr}.'
          : (backCents > 0 ? 'Return ${sale.number} saved. ${creditCents.asLkr} taken off the account. Give back ${backCents.asLkr}.' : 'Return ${sale.number} saved. ${sale.totalCents.asLkr} taken off the account.'),
    );
    _select(sale.id);
    unawaited(_print(sale));
    return true;
  }

  Widget _listPane(List<SaleSummary> bills) {
    final DateTime now = DateTime.now();
    final List<SaleSummary> visible = bills.where((SaleSummary bill) => _period.includes(bill.createdAt, now) && bill.matches(_searchController.text)).toList();
    return SizedBox(
      width: AppSpacing.listPaneWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaneHeader(
            subtitle: '${visible.length} BILLS  ·  ${_period.label.toUpperCase()}',
            title: 'Bills',
            trailing: SizedBox(
              width: AppSpacing.actionButtonWidth,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.qr_code_scanner, size: AppSpacing.iconButton),
                label: const Text('Find Serial', maxLines: 1, overflow: TextOverflow.ellipsis),
                onPressed: () => unawaited(_findSerial()),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
            child: AppTextField(
              controller: _searchController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Search Bill, Customer, Item or IMEI',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
            child: SegmentedChoice<BillPeriod>(labelOf: (BillPeriod period) => period.label, onSelected: (BillPeriod period) => setState(() => _period = period), options: BillPeriod.values, selected: _period),
          ),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(icon: Icons.receipt_long_outlined, message: bills.isEmpty ? 'Every completed sale and return appears here.' : 'Nothing matches that search.', title: bills.isEmpty ? 'No bills yet' : 'No matching bills')
                : ListView.separated(
                    itemBuilder: (BuildContext context, int index) => BillTile(isSelected: visible[index].id == _selectedId, onTap: () => _select(visible[index].id), summary: visible[index]),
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

  Widget _tenderRow(Tender tender, bool isReturn) => _paymentRow(_tenderLabel(tender, isReturn), tender.amountCents);

  String _tenderLabel(Tender tender, bool isReturn) {
    if (tender.reference.startsWith(Sale.exchangeReference)) return isReturn ? 'Credit to Exchange' : 'Exchange  ·  ${tender.reference}';
    if (isReturn) return tender.method == PaymentMethod.credit ? 'Taken Off Account' : 'Cash Given Back';
    return tender.detail.isEmpty ? tender.method.label : '${tender.method.label}  ·  ${tender.detail}';
  }

  Widget _paymentRow(String label, int cents) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.label),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(cents.asLkr, maxLines: 1, style: AppTextStyles.totalsValue),
      ],
    ),
  );

  Widget _detail(Sale sale) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(
        subtitle: sale.customerName.isEmpty ? _dateFormat.format(sale.createdAt).toUpperCase() : '${_dateFormat.format(sale.createdAt).toUpperCase()}  ·  ${sale.customerName}',
        title: sale.isReturn ? '${sale.number}  ·  Return' : sale.number,
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(0, AppSpacing.sm, 0, AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (sale.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.sm),
                  child: Text('DELIVERY  ·  ${sale.note}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                ),
              for (int index = 0; index < sale.lines.length; index++) ...<Widget>[
                if (index > 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
                    child: DottedDivider(color: AppColors.divider),
                  ),
                CartLineTile(line: sale.lines[index], position: index + 1, showsVatMark: _showsVat),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.xl, AppSpacing.screenPadding, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SectionHeader(label: 'PAYMENT'),
                    if (sale.discountCents > 0) TotalsRow(cents: sale.subtotalCents, label: 'Subtotal'),
                    if (sale.discountCents > 0) const SizedBox(height: AppSpacing.sm),
                    if (sale.discountCents > 0) TotalsRow(cents: -sale.discountCents, label: sale.isReturn ? 'Discount Share' : 'Discount'),
                    if (sale.discountCents > 0) const SizedBox(height: AppSpacing.sm),
                    TotalsRow(cents: sale.totalCents, isBold: true, label: sale.isReturn ? 'Refund' : 'Total'),
                    if (_showsVat) const SizedBox(height: AppSpacing.sm),
                    if (_showsVat) TotalsRow(cents: sale.printableVatCents, label: 'VAT ${TaxMode.vatRatePercent}% Included'),
                    for (final Tender tender in sale.tenders) _tenderRow(tender, sale.isReturn),
                    if (sale.changeCents > 0) _paymentRow('Change Given', sale.changeCents),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
        child: Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.print_outlined, size: AppSpacing.iconButton),
                label: const Text('Reprint', maxLines: 1, overflow: TextOverflow.ellipsis),
                onPressed: () => unawaited(_print(sale)),
              ),
            ),
            if ((sale.customer?.phone ?? '').isNotEmpty) const SizedBox(width: AppSpacing.md),
            if ((sale.customer?.phone ?? '').isNotEmpty)
              Expanded(
                child: OutlinedButton(onPressed: () => unawaited(_sendWhatsApp(sale)), child: const Text('WhatsApp', maxLines: 1)),
              ),
            if (!sale.isReturn) const SizedBox(width: AppSpacing.md),
            if (!sale.isReturn)
              Expanded(
                child: OutlinedButton(onPressed: _isBusy ? null : () => unawaited(_void(sale)), style: AppTheme.dangerButton, child: const Text('Void Bill', maxLines: 1)),
              ),
            if (!sale.isReturn) const SizedBox(width: AppSpacing.md),
            if (!sale.isReturn)
              Expanded(
                child: FilledButton(
                  onPressed: _isBusy ? null : () => unawaited(_startReturn(sale)),
                  child: const Text('Return Items', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _detailPane() {
    final String? selectedId = _selectedId;
    if (selectedId == null) return const EmptyState(icon: Icons.touch_app_outlined, message: 'Pick a bill on the left to reprint it or take back items.', title: 'No bill selected');
    return ref
        .watch(saleProvider(selectedId))
        .when(
          data: (Sale? sale) => sale == null ? const EmptyState(icon: Icons.search_off_outlined, message: 'This bill is no longer on the tablet.', title: 'Bill not found') : _detail(sale),
          error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'The bill could not be read from this tablet.', title: 'Something went wrong'),
          loading: () => const Center(child: AppLoader()),
        );
  }

  Widget _layout(List<SaleSummary> bills) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _listPane(bills),
      const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
      Expanded(child: _detailPane()),
    ],
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(billsControllerProvider)
      .when(
        data: _layout,
        error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Bills could not be read from this tablet.', title: 'Something went wrong'),
        loading: () => const Center(child: AppLoader()),
      );
}
