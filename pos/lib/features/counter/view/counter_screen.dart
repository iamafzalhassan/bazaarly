import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../models/cart_line.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/customer_account.dart';
import '../../../models/day_closed_exception.dart';
import '../../../models/held_bill.dart';
import '../../../models/item.dart';
import '../../../models/payment_method.dart';
import '../../../models/price_tier.dart';
import '../../../models/quote.dart';
import '../../../models/quote_status.dart';
import '../../../models/sale.dart';
import '../../../models/serial_sold_exception.dart';
import '../../../models/tender.dart';
import '../../../printing/print_outcome.dart';
import '../../customers/widgets/customer_card.dart';
import '../../customers/widgets/customer_picker_sheet.dart';
import '../../shell/widgets/manager_approval_sheet.dart';
import '../controller/cart_line_serials.dart';
import '../controller/counter_controller.dart';
import '../controller/counter_state.dart';
import '../controller/quotes_providers.dart';
import '../widgets/cart_line_tile.dart';
import '../widgets/held_bills_sheet.dart';
import '../widgets/hold_sheet.dart';
import '../widgets/item_card.dart';
import '../widgets/line_edit_sheet.dart';
import '../widgets/quick_sale_sheet.dart';
import '../widgets/quote_sheet.dart';
import '../widgets/quotes_sheet.dart';
import '../widgets/totals_row.dart';
import '../widgets/variant_picker_sheet.dart';
import 'charge_screen.dart';
import 'counter_tile.dart';

class CounterScreen extends ConsumerStatefulWidget {
  const CounterScreen({super.key});

  @override
  ConsumerState<CounterScreen> createState() => _CounterScreenState();
}

class _CounterScreenState extends ConsumerState<CounterScreen> {
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  final FocusNode _searchFocus = FocusNode();

  final TextEditingController _searchController = TextEditingController();

  List<CounterTile> _visibleTiles = const <CounterTile>[];

  String? _filteredQuery;

  List<CatalogueEntry>? _filteredSource;

  void _refresh(String _) => setState(() {});

  void _addByCode(String value) {
    final String code = value.trim().toUpperCase();
    final List<CatalogueEntry> entries = ref.read(itemsControllerProvider).valueOrNull ?? <CatalogueEntry>[];
    final CatalogueEntry? match = code.isEmpty ? null : entries.where((CatalogueEntry entry) => !entry.item.isArchived && entry.item.code == code).firstOrNull;
    if (match == null) {
      if (code.isNotEmpty) context.showBriefSnackBar('No item has the code $code. Use Quick Sale or add it in Items.');
      return;
    }
    _addEntry(match);
    _searchController.clear();
    setState(() {});
    _searchFocus.requestFocus();
  }

  void _addEntry(CatalogueEntry entry) {
    unawaited(HapticFeedback.selectionClick());
    ref.read(counterControllerProvider.notifier).addItem(entry.item);
    if (!entry.item.tracksSerials) return;
    final CounterState counter = ref.read(counterControllerProvider);
    final int index = counter.lines.lastIndexWhere((CartLine line) => line.item?.id == entry.item.id);
    if (index >= 0) unawaited(_editLine(index, counter.lines[index], counter.tier, focusesSerials: true));
  }

  Future<void> _pick(CatalogueEntry entry) {
    final List<CatalogueEntry> variants = _variantsOf(entry);
    if (variants.length < 2) {
      _addEntry(entry);
      return Future<void>.value();
    }
    return _openSheet(VariantPickerSheet(onPick: _addEntry, tier: ref.read(counterControllerProvider).tier, variants: variants));
  }

  List<CatalogueEntry> _variantsOf(CatalogueEntry entry) {
    final List<CatalogueEntry> entries = ref.read(itemsControllerProvider).valueOrNull ?? <CatalogueEntry>[];
    final Set<String> ids = <String>{
      for (final Item item in CatalogueEntry.variantsOf(entries, entry.item))
        if (!item.isArchived) item.id,
    };
    return entries.where((CatalogueEntry candidate) => ids.contains(candidate.item.id)).toList();
  }

  Future<void> _openSheet(Widget sheet) => showModalBottomSheet<void>(
    builder: (BuildContext context) => sheet,
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _editLine(int index, CartLine line, PriceTier tier, {bool focusesSerials = false}) => _openSheet(
    LineEditSheet(
      focusesSerials: focusesSerials,
      line: line,
      noteLabel: ref.read(settingsControllerProvider).lineNoteLabel,
      onApproveBargain: ref.read(ownerSessionControllerProvider.notifier).needsApproval ? () => requestManagerApproval(context, 'A cashier is selling below the price. A manager or the owner must approve.') : null,
      onCheckSerials: ref.read(counterControllerProvider.notifier).serialProblem,
      onRemove: () => ref.read(counterControllerProvider.notifier).removeLine(index),
      onSave: (CartLine updated) => ref.read(counterControllerProvider.notifier).replaceLine(index, updated),
      tier: tier,
    ),
  );

  Future<void> _quickSale() => _openSheet(QuickSaleSheet(onAdd: ref.read(counterControllerProvider.notifier).addQuickSale));

  Future<void> _pickCustomer(CustomerAccount? current) => _openSheet(CustomerPickerSheet(onSelected: ref.read(counterControllerProvider.notifier).setAccount, selectedId: current?.customer.id));

  Future<void> _showHeld() => _openSheet(HeldBillsSheet(onResume: (HeldBill bill) => unawaited(_resume(bill))));

  Future<void> _resume(HeldBill bill) async {
    if (!ref.read(counterControllerProvider).isEmpty) {
      context.showBriefSnackBar('Charge or hold the current bill before opening a held one.');
      return;
    }
    await ref.read(counterControllerProvider.notifier).resume(bill);
  }

  Future<void> _hold(CounterState counter) => _openSheet(
    HoldSheet(
      canTakeAdvance: counter.account != null,
      defaultLabel: counter.account?.customer.name ?? 'HELD AT ${_timeFormat.format(DateTime.now()).toUpperCase()}',
      onHold: (String label, int advanceCents, PaymentMethod method) => _confirmHold(counter, label, advanceCents, method),
    ),
  );

  Future<bool> _confirmHold(CounterState counter, String label, int advanceCents, PaymentMethod method) async {
    final CustomerAccount? account = counter.account;
    try {
      if (account != null && advanceCents > 0) await ref.read(customersControllerProvider.notifier).receivePayment(account.customer, Tender(amountCents: advanceCents, reference: 'ADVANCE', method: method));
      await ref.read(counterControllerProvider.notifier).hold(advanceCents > 0 ? 'ORDER  ·  $label  ·  ADVANCE ${advanceCents.asAmount}' : label);
    } on DayClosedException catch (error) {
      if (mounted) context.showErrorSnackBar(error.message);
      return false;
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The bill could not be held. Try again.');
      return false;
    }
    if (mounted) context.showBriefSnackBar('Bill held as $label. Open it again from Held Bills.');
    return true;
  }

  Future<void> _startCharge(CounterState counter) {
    final String? duplicate = counter.duplicateSerial;
    if (duplicate != null) {
      context.showErrorSnackBar('Serial $duplicate is on the bill twice. Remove one before charging.');
      return Future<void>.value();
    }
    final int index = counter.firstLineNeedingSerials;
    if (index < 0) return _charge(counter);
    final CartLine line = counter.lines[index];
    context.showErrorSnackBar('Line ${index + 1}, ${line.description}: ${line.serialStatus}. Scan one serial per unit before charging.');
    return _editLine(index, line, counter.tier, focusesSerials: true);
  }

  Future<void> _charge(CounterState counter) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext context) => Consumer(
        builder: (BuildContext context, WidgetRef ref, Widget? child) => ChargeScreen(
          account: counter.account,
          billNumber: ref.read(counterControllerProvider.notifier).pendingBillNumber,
          exchangeCents: counter.exchangeCents,
          exchangeCreditOwedCents: counter.exchangeCreditOwedCents,
          onAccountChanged: ref.read(counterControllerProvider.notifier).setAccount,
          onApproveDiscount: ref.read(ownerSessionControllerProvider.notifier).needsApproval ? () => requestManagerApproval(context, 'A cashier is giving a discount. A manager or the owner must approve.') : null,
          onCharge: _completeSale,
          subtotalCents: ref.watch(counterControllerProvider.select((CounterState state) => state.subtotalCents)),
          takesDeliveryNote: ref.read(settingsControllerProvider).takesDeliveryNote,
        ),
      ),
    ),
  );

  Future<bool> _completeSale(int discountCents, List<Tender> tenders, String note) async {
    final CounterController controller = ref.read(counterControllerProvider.notifier);
    final BuildContext messenger = ScaffoldMessenger.of(context).context;
    final ({Sale? returnSale, Sale sale}) result;
    try {
      result = await controller.charge(discountCents: discountCents, note: note, tenders: tenders);
    } on SerialSoldException catch (error) {
      if (messenger.mounted) messenger.showErrorSnackBar('${error.message} Nothing was charged.');
      return false;
    } on DayClosedException catch (error) {
      if (messenger.mounted) messenger.showErrorSnackBar('${error.message} Nothing was charged.');
      return false;
    } catch (_) {
      if (messenger.mounted) messenger.showErrorSnackBar('The sale could not be saved. Nothing was charged. Try again.');
      return false;
    }
    final Sale sale = result.sale;
    final Sale? returnSale = result.returnSale;
    unawaited(HapticFeedback.mediumImpact());
    if (mounted) _searchController.clear();
    if (!messenger.mounted) return true;
    messenger.showSuccessSnackBar(sale.changeCents > 0 ? 'Bill ${sale.number} saved. Give ${sale.changeCents.asLkr} change.' : 'Bill ${sale.number} saved.');
    unawaited(_printAll(controller, messenger, <Sale>[?returnSale, sale]));
    return true;
  }

  Future<void> _printAll(CounterController controller, BuildContext messenger, List<Sale> sales) async {
    for (final Sale sale in sales) {
      await _printWith(controller, messenger, sale);
    }
  }

  Future<void> _printWith(CounterController controller, BuildContext messenger, Sale sale) async {
    final PrintOutcome outcome = await controller.printSale(sale);
    if (outcome.isSent || !messenger.mounted) return;
    messenger.showBriefSnackBar(
      outcome.message(sale.number),
      action: SnackBarAction(label: 'Print Again', onPressed: () => unawaited(_printWith(controller, messenger, sale))),
    );
  }

  Future<void> _print(Sale sale) => _printWith(ref.read(counterControllerProvider.notifier), ScaffoldMessenger.of(context).context, sale);

  Future<void> _quote(CounterState counter) => _openSheet(QuoteSheet(defaultLabel: counter.account?.customer.name ?? '', onPrintOnly: () => unawaited(_printQuote()), onSave: _saveQuote));

  Future<void> _printQuote() async {
    final PrintOutcome outcome = await ref.read(counterControllerProvider.notifier).printQuote();
    if (!mounted) return;
    outcome.isSent ? context.showSuccessSnackBar('Quotation printed. The bill is still open.') : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<bool> _saveQuote(String label, int validDays) async {
    final Quote quote;
    try {
      quote = await ref.read(counterControllerProvider.notifier).saveQuote(label: label, validDays: validDays);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The quote could not be saved. Try again.');
      return false;
    }
    if (mounted) context.showSuccessSnackBar('Quote ${quote.number} saved. Open it again from Quotes.');
    unawaited(_printSavedQuote(quote));
    return true;
  }

  Future<void> _printSavedQuote(Quote quote) async {
    final PrintOutcome outcome = await ref.read(quotesControllerProvider.notifier).printQuote(quote);
    if (outcome.isSent || !mounted) return;
    context.showBriefSnackBar(
      outcome.message(quote.number),
      action: SnackBarAction(label: 'Print Again', onPressed: () => unawaited(_printSavedQuote(quote))),
    );
  }

  Future<void> _showQuotes() => _openSheet(QuotesSheet(onPrint: (Quote quote) => unawaited(_printSavedQuote(quote)), onReopen: (Quote quote) => unawaited(_reopenQuote(quote)), onShare: (Quote quote) => unawaited(_shareQuote(quote))));

  Future<void> _reopenQuote(Quote quote) async {
    final CounterState counter = ref.read(counterControllerProvider);
    if (!counter.isEmpty || counter.isExchange) {
      context.showBriefSnackBar('Charge or hold the current bill before opening a quote.');
      return;
    }
    await ref.read(counterControllerProvider.notifier).reopenQuote(quote);
    if (mounted && quote.statusAt(DateTime.now()) != QuoteStatus.open) context.showBriefSnackBar('${quote.number} is ${quote.statusAt(DateTime.now()).label}. Check the prices before charging.');
  }

  Future<void> _shareQuote(Quote quote) async {
    final bool isOpened = await ref.read(quotesControllerProvider.notifier).sendOnWhatsApp(quote);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Widget _catalogue(List<CatalogueEntry> entries, PriceTier tier) {
    final List<CounterTile> visible = _filter(entries);
    if (visible.isEmpty) {
      return EmptyState(
        icon: entries.isEmpty ? Icons.inventory_2_outlined : Icons.search_off_outlined,
        message: entries.isEmpty ? 'Add items in the Items tab, or use Quick Sale for anything not listed.' : 'Nothing matches that search. Use Quick Sale for anything not listed.',
        title: entries.isEmpty ? 'No items yet' : 'No matching items',
      );
    }
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(crossAxisSpacing: AppSpacing.md, mainAxisExtent: AppSpacing.itemCardHeight, mainAxisSpacing: AppSpacing.md, maxCrossAxisExtent: AppSpacing.itemCardMaxWidth),
      itemBuilder: (BuildContext context, int index) => ItemCard(entry: visible[index].entry, onTap: () => unawaited(_pick(visible[index].entry)), tier: tier, variants: visible[index].variants),
      itemCount: visible.length,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
    );
  }

  List<CounterTile> _filter(List<CatalogueEntry> entries) {
    final String query = _searchController.text;
    if (identical(entries, _filteredSource) && query == _filteredQuery) return _visibleTiles;
    _filteredSource = entries;
    _filteredQuery = query;
    _visibleTiles = CounterTile.build(entries.where((CatalogueEntry entry) => !entry.item.isArchived && entry.item.matches(query)).toList());
    return _visibleTiles;
  }

  Widget _cataloguePane(CounterState counter) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(
        subtitle: 'NEXT BILL ${ref.read(counterControllerProvider.notifier).pendingBillNumber}',
        title: 'Counter',
        trailing: SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.bolt_outlined, size: AppSpacing.iconButton),
            label: const Text('Quick Sale', maxLines: 1),
            onPressed: () => unawaited(_quickSale()),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
        child: AppTextField(
          controller: _searchController,
          inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
          focusNode: _searchFocus,
          label: 'Search or Scan a Code',
          onChanged: _refresh,
          onSubmitted: _addByCode,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.search,
        ),
      ),
      Expanded(
        child: ref
            .watch(itemsControllerProvider)
            .when(
              data: (List<CatalogueEntry> entries) => _catalogue(entries, counter.tier),
              error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'The item list could not be read from this tablet.', title: 'Something went wrong'),
              loading: () => const Center(child: AppLoader()),
            ),
      ),
    ],
  );

  Widget _lines(CounterState counter) {
    if (counter.isEmpty) {
      return const SliverFillRemaining(
        child: EmptyState(icon: Icons.receipt_long_outlined, message: 'Tap an item to add it. Tap a line to change the unit, quantity or price.', title: 'The bill is empty'),
      );
    }
    return SliverList.separated(
      itemBuilder: (BuildContext context, int index) => CartLineTile(
        line: counter.lines[index],
        onDecrease: () => ref.read(counterControllerProvider.notifier).decreaseLine(index),
        onIncrease: () => ref.read(counterControllerProvider.notifier).increaseLine(index),
        onTap: () => unawaited(_editLine(index, counter.lines[index], counter.tier)),
        position: index + 1,
      ),
      itemCount: counter.lines.length,
      separatorBuilder: (BuildContext context, int index) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
        child: DottedDivider(color: AppColors.divider),
      ),
    );
  }

  Widget _billPane(CounterState counter) {
    final int heldCount = ref.watch(heldBillsControllerProvider.select((AsyncValue<List<HeldBill>> bills) => bills.valueOrNull?.length ?? 0));
    final int toAccountCents = counter.exchangeToAccountCents(counter.subtotalCents);
    return Container(
      color: AppColors.surfaceSunken,
      width: AppSpacing.cartPaneWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaneHeader(
            subtitle: counter.isEmpty ? 'NO LINES YET' : '${counter.lines.length} ${counter.lines.length == 1 ? 'LINE' : 'LINES'}',
            title: counter.isExchange ? 'Exchange' : counter.quote?.number ?? 'Bill',
            trailing: _billAction(counter),
          ),
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: <Widget>[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, 0),
                  sliver: SliverToBoxAdapter(
                    child: CustomerCard(account: counter.account, onTap: () => unawaited(_pickCustomer(counter.account))),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.md, AppSpacing.screenPadding, AppSpacing.md),
                  sliver: SliverToBoxAdapter(
                    child: SegmentedChoice<PriceTier>(labelOf: (PriceTier tier) => tier.label, onSelected: ref.read(counterControllerProvider.notifier).setTier, options: PriceTier.values, selected: counter.tier),
                  ),
                ),
                _lines(counter),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const DottedDivider(),
                const SizedBox(height: AppSpacing.md),
                TotalsRow(cents: counter.subtotalCents, isBold: !counter.isExchange, label: 'Total'),
                if (counter.isExchange) const SizedBox(height: AppSpacing.sm),
                if (counter.isExchange) TotalsRow(cents: -counter.exchangeCents, label: 'Exchange Credit'),
                if (counter.isExchange && toAccountCents > 0) const SizedBox(height: AppSpacing.sm),
                if (counter.isExchange && toAccountCents > 0) TotalsRow(cents: toAccountCents, label: 'Back to Account'),
                if (counter.isExchange) const SizedBox(height: AppSpacing.sm),
                if (counter.isExchange) TotalsRow(cents: (counter.subtotalCents - counter.exchangeCents + toAccountCents).abs(), isBold: true, label: counter.subtotalCents >= counter.exchangeCents ? 'To Pay' : 'Give Back'),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    if (!counter.isExchange) ...<Widget>[
                      Expanded(
                        child: counter.isEmpty
                            ? OutlinedButton(onPressed: () => unawaited(_showQuotes()), child: const Text('Quotes', maxLines: 1))
                            : OutlinedButton(onPressed: () => unawaited(_quote(counter)), child: const Text('Quote', maxLines: 1)),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: counter.isEmpty
                            ? OutlinedButton(
                                onPressed: heldCount == 0 ? null : () => unawaited(_showHeld()),
                                child: Text(heldCount == 0 ? 'No Held Bills' : 'Held Bills ($heldCount)', maxLines: 1, overflow: TextOverflow.ellipsis),
                              )
                            : OutlinedButton(onPressed: () => unawaited(_hold(counter)), child: const Text('Hold', maxLines: 1)),
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: counter.isEmpty ? null : () => unawaited(_startCharge(counter)),
                        child: Text(_chargeLabel(counter), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _chargeLabel(CounterState counter) {
    if (counter.isEmpty) return 'Charge';
    if (!counter.isExchange) return 'Charge ${counter.subtotalCents.asLkr}';
    final int dueCents = counter.subtotalCents - counter.exchangeCents;
    if (dueCents >= 0) return 'Exchange and Charge ${dueCents.asLkr}';
    final int cashCents = -dueCents - counter.exchangeToAccountCents(counter.subtotalCents);
    return cashCents > 0 ? 'Exchange and Give ${cashCents.asLkr}' : 'Exchange to Account';
  }

  Widget? _billAction(CounterState counter) {
    final Sale? lastSale = counter.lastSale;
    if (counter.isExchange) return TextButton(onPressed: () => unawaited(_confirmClear(counter)), child: const Text('Cancel Exchange', maxLines: 1));
    if (!counter.isEmpty) return TextButton(onPressed: () => unawaited(_confirmClear(counter)), child: const Text('Clear', maxLines: 1));
    if (lastSale == null) return null;
    return TextButton.icon(
      icon: const Icon(Icons.print_outlined, size: AppSpacing.iconButton),
      label: const Text('Reprint Last', maxLines: 1),
      onPressed: () => unawaited(_print(lastSale)),
    );
  }

  Future<void> _confirmClear(CounterState counter) async {
    final CounterController controller = ref.read(counterControllerProvider.notifier);
    if (counter.isEmpty) {
      controller.cancelExchange();
      return;
    }
    final bool isConfirmed = await ConfirmDialog.show(
      context,
      cancelLabel: 'Keep Bill',
      confirmLabel: counter.isExchange ? 'Cancel Exchange' : 'Clear Bill',
      isDanger: true,
      message: '${counter.lines.length} ${counter.lines.length == 1 ? 'line' : 'lines'} for ${counter.subtotalCents.asLkr} will be removed. Nothing is saved.',
      title: counter.isExchange ? 'Cancel this exchange?' : 'Clear this bill?',
    );
    if (!isConfirmed) return;
    counter.isExchange ? controller.cancelExchange() : controller.clear();
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CounterState counter = ref.watch(counterControllerProvider);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: _cataloguePane(counter)),
        const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
        _billPane(counter),
      ],
    );
  }
}
