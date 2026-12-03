import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../models/activity_entry.dart';
import '../../../models/catalogue_entry.dart';
import '../../../models/item_profit.dart';
import '../../../models/payment_method.dart';
import '../../../models/report.dart';
import '../../../models/report_period.dart';
import '../../../models/shop_profile.dart';
import '../../../models/stock_health.dart';
import '../../../models/tax_mode.dart';
import '../../counter/widgets/totals_row.dart';
import '../controller/reports_export_controller.dart';
import 'report_view.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  static const int _warnPercent = 80;
  static const int _yearsBack = 10;

  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _timeFormat = DateFormat('dd MMM h:mm a');

  ReportPeriod _period = ReportPeriod.today;

  ReportView _view = ReportView.summary;

  ReportRange? _customRange;

  String get _subtitle {
    if (!_view.usesPeriod) return 'ITEMS IN STOCK WITH NO SALES IN ${StockHealth.windowDays} DAYS, OR OVER ${StockHealth.coverDaysLimit} DAYS OF STOCK';
    final ReportRange? custom = _customRange;
    if (_period != ReportPeriod.custom || custom == null) return _period.label.toUpperCase();
    return '${_dayFormat.format(custom.from)} TO ${_dayFormat.format(custom.lastDay)}'.toUpperCase();
  }

  ReportRange get _range => _period == ReportPeriod.custom ? _customRange ?? ReportRange.of(ReportPeriod.today, DateTime.now()) : ReportRange.of(_period, DateTime.now());

  void _selectPeriod(ReportPeriod period) => period == ReportPeriod.custom ? unawaited(_pickCustom()) : setState(() => _period = period);

  Future<void> _pickCustom() async {
    final ReportRange current = _range;
    final DateTime now = DateTime.now();
    final DateTimeRange? picked = await showDateRangePicker(
      builder: (BuildContext context, Widget? child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
          child: child,
        ),
      ),
      context: context,
      firstDate: DateTime(now.year - _yearsBack),
      initialDateRange: DateTimeRange(end: current.lastDay, start: current.from),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customRange = ReportRange.days(first: picked.start, last: picked.end);
      _period = ReportPeriod.custom;
    });
  }

  Future<void> _exportReport() async {
    final ReportsExportController exporter = ref.read(reportsExportControllerProvider.notifier);
    switch (_view) {
      case ReportView.summary:
        final Report? report = ref.read(rangeReportProvider(_range)).value;
        if (report != null) _showSaved(await exporter.exportReport(_range, report));
      case ReportView.itemProfit:
        final List<ItemProfit>? profits = ref.read(itemProfitProvider(_range)).value;
        if (profits != null) _showSaved(await exporter.exportItemProfit(_range, profits));
      case ReportView.stockHealth:
        final List<StockHealth>? items = ref.read(stockHealthProvider).value;
        if (items != null) _showSaved(await exporter.exportStockHealth(items));
    }
  }

  bool _hasData() => switch (_view) {
    ReportView.summary => ref.watch(rangeReportProvider(_range)).hasValue,
    ReportView.itemProfit => ref.watch(itemProfitProvider(_range)).hasValue,
    ReportView.stockHealth => ref.watch(stockHealthProvider).hasValue,
  };

  Future<void> _exportSales() async {
    final String? path;
    try {
      path = await ref.read(reportsExportControllerProvider.notifier).exportSales(_range);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The bills could not be read from this tablet.');
      return;
    }
    _showSaved(path);
  }

  void _showSaved(String? path) {
    if (!mounted) return;
    path == null ? context.showErrorSnackBar('The CSV file could not be saved.') : context.showSuccessSnackBar('Saved to $path');
  }

  Widget _topItemRow(TopItem item, int rank) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.indexColumn,
          child: Text('$rank', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(item.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${item.qtyMilli.asQuantity} ${item.unitName} SOLD', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(item.amountCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  Widget _activityRow(ActivityEntry entry) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text(_timeFormat.format(entry.createdAt).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('${entry.action}  ·  ${entry.staffName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(entry.detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _stock(List<CatalogueEntry> entries) {
    final List<CatalogueEntry> active = entries.where((CatalogueEntry entry) => !entry.item.isArchived).toList();
    final int valueCents = active.fold(0, (int sum, CatalogueEntry entry) => sum + ((entry.stockMilli + entry.godownMilli) * entry.item.baseUnit.costCents + milliPerUnit ~/ 2) ~/ milliPerUnit);
    return StatRow(
      children: <Widget>[
        StatTile(label: 'VALUE AT COST', value: valueCents.asLkr),
        StatTile(label: 'RUNNING LOW', value: '${active.where((CatalogueEntry entry) => entry.isLow).length}', valueColor: AppColors.warning),
        StatTile(label: 'OUT OF STOCK', value: '${active.where((CatalogueEntry entry) => entry.isOut).length}', valueColor: AppColors.danger),
      ],
    );
  }

  Widget _thresholdRow(String label, int turnoverCents, int thresholdCents) {
    final int percent = thresholdCents <= 0 ? 0 : turnoverCents * 100 ~/ thresholdCents;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text('$label at ${thresholdCents.asLkr}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.label),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          '$percent% REACHED',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.overline.copyWith(color: percent >= _warnPercent ? AppColors.danger : AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _report(Report report, ShopProfile profile) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      StatRow(
        children: <Widget>[
          StatTile(label: 'NET SALES', value: report.netSalesCents.asLkr),
          StatTile(label: 'BILLS', value: '${report.billCount}'),
          StatTile(label: 'AVERAGE BILL', value: report.averageBillCents.asLkr),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      StatRow(
        children: <Widget>[
          StatTile(label: 'PROFIT', value: report.profitCents.asLkr, valueColor: report.profitCents >= 0 ? AppColors.success : AppColors.danger),
          StatTile(label: 'EXPENSES', value: report.expensesCents.asLkr),
          StatTile(label: 'AFTER EXPENSES', value: report.netAfterExpensesCents.asLkr, valueColor: report.netAfterExpensesCents >= 0 ? AppColors.success : AppColors.danger),
        ],
      ),
      if (report.linesWithoutCost > 0) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        Text('${report.linesWithoutCost} sold lines have no cost price, so profit leaves them out. Add costs in Items.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      ],
      const SizedBox(height: AppSpacing.xl),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _section('SALES', <Widget>[
                  TotalsRow(cents: report.salesCents, label: 'Sold'),
                  TotalsRow(cents: -report.discountCents, label: 'Discounts Given'),
                  TotalsRow(cents: -report.returnsCents, label: 'Returns'),
                  if (report.vatCents != 0 || profile.taxMode == TaxMode.vat) TotalsRow(cents: report.vatCents, label: 'VAT Inside Net Sales'),
                  TotalsRow(cents: report.owedCents, label: 'Customers Owe You Now'),
                  if (report.badDebtCents > 0) TotalsRow(cents: -report.badDebtCents, label: 'Bad Debts Written Off'),
                ]),
                const SizedBox(height: AppSpacing.xl),
                _section('MONEY IN BY METHOD', <Widget>[
                  if (report.byMethod.isEmpty) const Text('No payments in this period.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                  for (final PaymentMethod method in PaymentMethod.values)
                    if (report.byMethod.containsKey(method)) TotalsRow(cents: report.byMethod[method] ?? 0, label: method == PaymentMethod.credit ? 'Sold on Credit' : method.label),
                ]),
                if (report.byStaff.length > 1) ...<Widget>[
                  const SizedBox(height: AppSpacing.xl),
                  _section('SALES BY STAFF', <Widget>[for (final MapEntry<String, int> entry in report.byStaff.entries) TotalsRow(cents: entry.value, label: entry.key)]),
                ],
                const SizedBox(height: AppSpacing.xl),
                _section('TAX REGISTRATION', <Widget>[
                  TotalsRow(cents: report.yearSalesCents, isBold: true, label: 'Turnover, Last 12 Months'),
                  _thresholdRow('SSCL', report.yearSalesCents, profile.ssclThresholdCents),
                  _thresholdRow('VAT', report.yearSalesCents, profile.vatThresholdCents),
                  Text('Registered as: ${profile.taxMode.label}. Check the current thresholds with the IRD and set them in Settings.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                  if (profile.taxMode == TaxMode.none && report.yearSalesCents >= profile.ssclThresholdCents)
                    const Text('Your turnover is over the SSCL threshold. Talk to your accountant about registering.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                ]),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _section('STOCK NOW', <Widget>[_stock(ref.watch(itemsControllerProvider).valueOrNull ?? <CatalogueEntry>[])]),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(label: 'TOP ITEMS'),
                if (report.topItems.isEmpty) const Text('Nothing sold in this period.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                for (int index = 0; index < report.topItems.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _topItemRow(report.topItems[index], index + 1)],
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(label: 'ACTIVITY'),
                ref
                    .watch(rangeActivityProvider(_range))
                    .when(
                      data: (List<ActivityEntry> entries) => entries.isEmpty
                          ? const Text('No discounts, bargains, removed lines or returns in this period.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                for (int index = 0; index < entries.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _activityRow(entries[index])],
                              ],
                            ),
                      error: (Object error, StackTrace stackTrace) => const Text('The activity log could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                      loading: () => const Center(child: AppLoader()),
                    ),
              ],
            ),
          ),
        ],
      ),
    ],
  );

  Widget _section(String label, List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SectionHeader(label: label),
      for (int index = 0; index < rows.length; index++) ...<Widget>[if (index > 0) const SizedBox(height: AppSpacing.sm), rows[index]],
    ],
  );

  Widget _profitRow(ItemProfit profit, int rank) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.indexColumn,
          child: Text('$rank', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(profit.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                profit.hasCost ? '${profit.qtyMilli.asQuantity} ${profit.unitName} SOLD  ·  ${profit.marginPercent}% MARGIN' : '${profit.qtyMilli.asQuantity} ${profit.unitName} SOLD  ·  ${profit.linesWithoutCost} LINES WITHOUT COST',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: profit.hasCost ? AppTextStyles.listSecondary : AppTextStyles.errorHint,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(profit.revenueCents.asAmount, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(
            profit.profitCents.asAmount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.amount.copyWith(color: profit.profitCents >= 0 ? AppColors.success : AppColors.danger),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  Widget _columnHeadings(String first, String second) => Row(
    children: <Widget>[
      const Spacer(),
      SizedBox(
        width: AppSpacing.amountColumn,
        child: Text(first, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline, textAlign: TextAlign.end),
      ),
      const SizedBox(width: AppSpacing.md),
      SizedBox(
        width: AppSpacing.amountColumn,
        child: Text(second, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline, textAlign: TextAlign.end),
      ),
    ],
  );

  Widget _itemProfit(List<ItemProfit> profits) {
    if (profits.isEmpty) return const EmptyState(icon: Icons.insights_outlined, message: 'Nothing was sold in this period.', title: 'No sales');
    final int revenueCents = profits.fold(0, (int sum, ItemProfit profit) => sum + profit.revenueCents);
    final int profitCents = profits.fold(0, (int sum, ItemProfit profit) => sum + profit.profitCents);
    final int missing = profits.where((ItemProfit profit) => !profit.hasCost).length;
    return _scrolling(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          StatRow(
            children: <Widget>[
              StatTile(label: 'SALES EXCLUDING VAT', value: revenueCents.asLkr),
              StatTile(label: 'PROFIT', value: profitCents.asLkr, valueColor: profitCents >= 0 ? AppColors.success : AppColors.danger),
              StatTile(label: 'MARGIN', value: revenueCents <= 0 ? '0%' : '${profitCents * 100 ~/ revenueCents}%'),
            ],
          ),
          if (missing > 0) const SizedBox(height: AppSpacing.sm),
          if (missing > 0) Text('$missing items have sold lines without a cost price, so their profit shows too high. Add costs in Items.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(label: 'MOST PROFITABLE FIRST'),
          _columnHeadings('SALES', 'PROFIT'),
          for (int index = 0; index < profits.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _profitRow(profits[index], index + 1)],
        ],
      ),
    );
  }

  Widget _healthRow(StockHealth item) {
    final DateTime? lastSoldAt = item.lastSoldAt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  item.kind == StockHealthKind.dead
                      ? '${item.stockMilli.asQuantity} ${item.unitName} IN STOCK  ·  ${lastSoldAt == null ? 'NEVER SOLD' : 'LAST SOLD ${_dayFormat.format(lastSoldAt).toUpperCase()}'}'
                      : '${item.stockMilli.asQuantity} ${item.unitName} IN STOCK  ·  ${item.soldMilli.asQuantity} SOLD IN ${StockHealth.windowDays} DAYS  ·  ${item.coverDays} DAYS OF STOCK',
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
            child: Text(item.costCents > 0 ? item.valueCents.asAmount : 'NO COST', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }

  Widget _stockHealth(List<StockHealth> items) {
    if (items.isEmpty) return const EmptyState(icon: Icons.inventory_2_outlined, message: 'Everything in stock has sold in the last 90 days at a healthy pace.', title: 'No slow or dead stock');
    int valueOf(StockHealthKind kind) => items.where((StockHealth item) => item.kind == kind).fold(0, (int sum, StockHealth item) => sum + item.valueCents);
    return _scrolling(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          StatRow(
            children: <Widget>[
              StatTile(label: 'DEAD STOCK AT COST', value: valueOf(StockHealthKind.dead).asLkr, valueColor: AppColors.danger),
              StatTile(label: 'SLOW STOCK AT COST', value: valueOf(StockHealthKind.slow).asLkr, valueColor: AppColors.warning),
              StatTile(label: 'ITEMS', value: '${items.length}'),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text('Money sitting on the shelf. Mark these down, return them to the supplier or stop reordering.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
          for (final StockHealthKind kind in StockHealthKind.values)
            if (items.any((StockHealth item) => item.kind == kind)) ...<Widget>[
              const SizedBox(height: AppSpacing.xl),
              SectionHeader(label: kind.label.toUpperCase()),
              for (final (int index, StockHealth item) in items.where((StockHealth item) => item.kind == kind).indexed) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _healthRow(item)],
            ],
        ],
      ),
    );
  }

  Widget _scrolling(Widget child) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding), child: child);

  Widget _body(ShopProfile profile) => switch (_view) {
    ReportView.summary =>
      ref
          .watch(rangeReportProvider(_range))
          .when(
            data: (Report report) => _scrolling(_report(report, profile)),
            error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'The report could not be read from this tablet.', title: 'Something went wrong'),
            loading: () => const Center(child: AppLoader()),
          ),
    ReportView.itemProfit =>
      ref
          .watch(itemProfitProvider(_range))
          .when(
            data: _itemProfit,
            error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Profit by item could not be read from this tablet.', title: 'Something went wrong'),
            loading: () => const Center(child: AppLoader()),
          ),
    ReportView.stockHealth =>
      ref
          .watch(stockHealthProvider)
          .when(
            data: _stockHealth,
            error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Stock could not be read from this tablet.', title: 'Something went wrong'),
            loading: () => const Center(child: AppLoader()),
          ),
  };

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      ref.invalidate(rangeActivityProvider);
      ref.invalidate(rangeReportProvider);
      ref.invalidate(itemProfitProvider);
      ref.invalidate(stockHealthProvider);
    }).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final ShopProfile profile = ref.watch(settingsControllerProvider);
    final bool isExporting = ref.watch(reportsExportControllerProvider);
    final bool hasReport = _hasData();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: _subtitle, title: 'Reports'),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
              child: SegmentedChoice<ReportView>(labelOf: (ReportView view) => view.label, onSelected: (ReportView view) => setState(() => _view = view), options: ReportView.values, selected: _view),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
                    child: _view.usesPeriod
                        ? SegmentedChoice<ReportPeriod>(labelOf: (ReportPeriod period) => period.label, onSelected: _selectPeriod, options: ReportPeriod.values, selected: _period)
                        : const SizedBox(height: AppSpacing.controlHeight),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              SizedBox(
                width: AppSpacing.actionButtonWidth,
                child: OutlinedButton(
                  onPressed: hasReport && !isExporting ? () => unawaited(_exportReport()) : null,
                  child: const Text('Export CSV', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              SizedBox(
                width: AppSpacing.actionButtonWidth,
                child: OutlinedButton(
                  onPressed: isExporting ? null : () => unawaited(_exportSales()),
                  child: const Text('Sales CSV', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: _body(profile)),
      ],
    );
  }
}
