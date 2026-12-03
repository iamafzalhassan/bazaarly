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
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/stock_location.dart';
import '../../../models/stock_take.dart';
import '../controller/stock_take_providers.dart';
import '../widgets/stock_take_sheet.dart';

class StockTakeScreen extends ConsumerStatefulWidget {
  const StockTakeScreen({super.key, required this.itemIds});

  final List<String> itemIds;

  @override
  ConsumerState<StockTakeScreen> createState() => _StockTakeScreenState();
}

class _StockTakeScreenState extends ConsumerState<StockTakeScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yy');

  final Map<String, int> _systemAtCount = <String, int>{};

  final Map<String, TextEditingController> _counts = <String, TextEditingController>{};

  final TextEditingController _searchController = TextEditingController();

  bool _isSaving = false;

  StockLocation _location = StockLocation.shop;

  bool get _hasCounts => _counts.values.any((TextEditingController controller) => controller.text.trim().isNotEmpty);

  void _refresh(String _) => setState(() {});

  TextEditingController _controllerFor(String itemId) => _counts.putIfAbsent(itemId, TextEditingController.new);

  int _systemOf(CatalogueEntry entry) => _systemAtCount[entry.item.id] ?? (_location == StockLocation.godown ? entry.godownMilli : entry.stockMilli);

  void _onCount(CatalogueEntry entry, String text) => setState(() {
    if (text.trim().isEmpty) {
      _systemAtCount.remove(entry.item.id);
      return;
    }
    _systemAtCount.putIfAbsent(entry.item.id, () => _location == StockLocation.godown ? entry.godownMilli : entry.stockMilli);
  });

  int? _countedOf(CatalogueEntry entry) {
    final String text = _counts[entry.item.id]?.text.trim() ?? '';
    return text.isEmpty ? null : text.asMilliOrNull;
  }

  List<StockTakeLine> _countedLines(List<CatalogueEntry> entries) => <StockTakeLine>[
    for (final CatalogueEntry entry in entries)
      if (_countedOf(entry) case final int counted)
        StockTakeLine(costCents: entry.item.baseUnit.costCents, countedMilli: counted, systemMilli: _systemOf(entry), itemId: entry.item.id, itemName: entry.item.name, unitName: entry.item.baseUnit.name),
  ];

  List<CatalogueEntry> _entries(List<CatalogueEntry> all) {
    final Map<String, CatalogueEntry> byId = <String, CatalogueEntry>{for (final CatalogueEntry entry in all) entry.item.id: entry};
    return <CatalogueEntry>[
      for (final String id in widget.itemIds)
        if (byId[id] case final CatalogueEntry entry) entry,
    ];
  }

  Future<void> _save(List<CatalogueEntry> entries) async {
    final List<StockTakeLine> lines = _countedLines(entries);
    if (lines.isEmpty || _isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    final StockTake take;
    try {
      take = await ref.read(itemsControllerProvider.notifier).saveStockTake(lines, _location);
    } catch (_) {
      if (!mounted) return;
      context.showErrorSnackBar('The count could not be saved. Try again.');
      setState(() => _isSaving = false);
      return;
    }
    unawaited(HapticFeedback.mediumImpact());
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _systemAtCount.clear();
      for (final TextEditingController controller in _counts.values) {
        controller.clear();
      }
    });
    context.showSuccessSnackBar('${take.number} saved. ${take.differentCount} items adjusted, ${take.valueCents.asLkr} at cost.');
  }

  Future<void> _export(List<CatalogueEntry> entries) async {
    final String? path;
    try {
      path = await ref.read(itemsControllerProvider.notifier).exportCountSheet(entries, _location);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The count sheet could not be saved.');
      return;
    }
    if (!mounted) return;
    path == null ? context.showErrorSnackBar('The count sheet could not be saved.') : context.showSuccessSnackBar('Saved to $path');
  }

  Future<void> _confirmLeave() async {
    final bool isLeaving = await ConfirmDialog.show(
      context,
      cancelLabel: 'Keep Counting',
      confirmLabel: 'Throw Away',
      isDanger: true,
      message: 'The counts you typed are not saved yet. Leaving throws them away.',
      title: 'Leave Without Saving?',
    );
    if (isLeaving && mounted) {
      for (final TextEditingController controller in _counts.values) {
        controller.clear();
      }
      Navigator.of(context).pop();
    }
  }

  Future<void> _showTake(StockTake take) => showModalBottomSheet<void>(
    builder: (BuildContext context) => StockTakeSheet(take: take),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Widget _row(CatalogueEntry entry) {
    final int system = _systemOf(entry);
    final int? counted = _countedOf(entry);
    final int difference = counted == null ? 0 : counted - system;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(entry.item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text('${entry.item.code.isEmpty ? 'NO CODE' : entry.item.code}  ·  SYSTEM ${system.asQuantity} ${entry.item.baseUnit.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: AppSpacing.actionButtonWidth,
            child: AppTextField(
              controller: _controllerFor(entry.item.id),
              inputFormatters: <TextInputFormatter>[ThousandsFormatter(decimalPlaces: entry.item.isDecimal ? 3 : 0)],
              keyboardType: TextInputType.numberWithOptions(decimal: entry.item.isDecimal),
              label: 'Counted',
              onChanged: (String text) => _onCount(entry, text),
              selectAllOnFocus: true,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: AppSpacing.amountColumn,
            child: Text(
              counted == null ? '' : (difference == 0 ? 'MATCHES' : '${difference > 0 ? '+' : ''}${difference.asQuantity}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.amount.copyWith(color: difference == 0 ? AppColors.success : AppColors.danger),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  Widget _countPane(List<CatalogueEntry> all) {
    final List<CatalogueEntry> entries = _entries(all);
    final List<CatalogueEntry> visible = entries.where((CatalogueEntry entry) => entry.item.matches(_searchController.text)).toList();
    final List<StockTakeLine> lines = _countedLines(entries);
    final int valueCents = lines.fold(0, (int sum, StockTakeLine line) => sum + line.valueCents);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(
          subtitle: '${entries.length} ITEMS TO COUNT IN THE ${_location.label.toUpperCase()}',
          title: 'Stock Take',
          trailing: SizedBox(
            width: AppSpacing.actionButtonWidth,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.download_outlined, size: AppSpacing.iconButton),
              label: const Text('Count Sheet', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => unawaited(_export(entries)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: AppTextField(
                  controller: _searchController,
                  inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                  label: 'Search by Name or Code',
                  onChanged: _refresh,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.search,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: SegmentedChoice<StockLocation>(
                  labelOf: (StockLocation location) => 'IN ${location.label.toUpperCase()}',
                  onSelected: (StockLocation location) => _hasCounts ? context.showBriefSnackBar('Save or clear the counts before switching place.') : setState(() => _location = location),
                  options: StockLocation.values,
                  selected: _location,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const EmptyState(icon: Icons.search_off_outlined, message: 'Nothing matches that search.', title: 'No matching items')
              : ListView.separated(
                  itemBuilder: (BuildContext context, int index) => _row(visible[index]),
                  itemCount: visible.length,
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
                  separatorBuilder: (BuildContext context, int index) => const DottedDivider(color: AppColors.divider),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${lines.length} COUNTED  ·  ${lines.where((StockTakeLine line) => line.differenceMilli != 0).length} DIFFERENT  ·  ITEMS LEFT BLANK STAY AS THEY ARE',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.overline,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    valueCents.asLkr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.totalsValueBold.copyWith(color: valueCents < 0 ? AppColors.danger : AppColors.textPrimary),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              SheetActions(
                primary: FilledButton(
                  onPressed: lines.isNotEmpty && !_isSaving ? () => unawaited(_save(entries)) : null,
                  child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Save Count and Adjust Stock', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                secondary: OutlinedButton(
                  onPressed: _isSaving ? null : () => _hasCounts ? unawaited(_confirmLeave()) : Navigator.of(context).pop(),
                  child: const Text('Close', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _takeTile(StockTake take) => TapCard(
    onTap: () => unawaited(_showTake(take)),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('${take.number}  ·  ${_dateFormat.format(take.createdAt).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${take.location.label.toUpperCase()}  ·  ${take.lines.length} COUNTED  ·  ${take.differentCount} OFF', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(
            take.valueCents.asAmount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.amount.copyWith(color: take.valueCents < 0 ? AppColors.danger : AppColors.textPrimary),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  Widget _historyPane() => SizedBox(
    width: AppSpacing.listPaneWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PaneHeader(subtitle: 'LOST OR FOUND AT COST', title: 'Past Counts'),
        Expanded(
          child: ref
              .watch(stockTakesProvider)
              .when(
                data: (List<StockTake> takes) => takes.isEmpty
                    ? const EmptyState(icon: Icons.fact_check_outlined, message: 'Saved counts show here with what was lost or found.', title: 'No counts yet')
                    : ListView.separated(
                        itemBuilder: (BuildContext context, int index) => _takeTile(takes[index]),
                        itemCount: takes.length,
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.screenPadding),
                        separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                      ),
                error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Past counts could not be read from this tablet.', title: 'Something went wrong'),
                loading: () => const Center(child: AppLoader()),
              ),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    for (final TextEditingController controller in _counts.values) {
      controller.dispose();
    }
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isSaving && !_hasCounts,
    onPopInvokedWithResult: (bool didPop, Object? result) {
      if (!didPop && !_isSaving) unawaited(_confirmLeave());
    },
    child: Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: ref
                  .watch(itemsControllerProvider)
                  .when(
                    data: _countPane,
                    error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Items could not be read from this tablet.', title: 'Something went wrong'),
                    loading: () => const Center(child: AppLoader()),
                  ),
            ),
            const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
            _historyPane(),
          ],
        ),
      ),
    ),
  );
}
