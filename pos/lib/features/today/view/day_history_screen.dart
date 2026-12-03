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
import '../../../core/widgets/tap_card.dart';
import '../../../models/cash_up.dart';
import '../../../models/day_close.dart';
import '../../../models/report_period.dart';
import '../../../printing/print_outcome.dart';
import '../providers/day_history_providers.dart';
import '../widgets/day_close_sheet.dart';

class DayHistoryScreen extends ConsumerStatefulWidget {
  const DayHistoryScreen({super.key});

  @override
  ConsumerState<DayHistoryScreen> createState() => _DayHistoryScreenState();
}

class _DayHistoryScreenState extends ConsumerState<DayHistoryScreen> {
  static const List<ReportPeriod> _periods = <ReportPeriod>[ReportPeriod.week, ReportPeriod.month, ReportPeriod.year];

  static final DateFormat _dayFormat = DateFormat('EEE dd MMM yy');
  static final DateFormat _timeFormat = DateFormat('dd MMM h:mm a');

  ReportPeriod _period = ReportPeriod.month;

  ReportRange get _range => ReportRange.of(_period, DateTime.now());

  Future<void> _showClose(DayClose close) => showModalBottomSheet<void>(
    builder: (BuildContext context) => DayCloseSheet(close: close, onPrint: () => _print(close), onSend: () => _send(close), summary: close.summary),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _print(DayClose close) async {
    final PrintOutcome outcome = await ref.read(todayControllerProvider.notifier).printClose(close);
    if (!mounted) return;
    outcome.isSent ? context.showSuccessSnackBar('${close.number} sent to the printer') : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<void> _send(DayClose close) async {
    final bool isOpened = await ref.read(todayControllerProvider.notifier).sendClose(close);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Widget _differenceText(int differenceCents, {required bool isCounted}) => SizedBox(
    width: AppSpacing.amountColumn,
    child: Text(
      !isCounted ? 'NOT COUNTED' : (differenceCents == 0 ? 'MATCHED' : '${differenceCents > 0 ? '+' : '-'}${differenceCents.abs().asAmount}'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.amount.copyWith(color: !isCounted ? AppColors.warning : (differenceCents == 0 ? AppColors.success : AppColors.danger)),
      textAlign: TextAlign.end,
    ),
  );

  Widget _closeTile(DayClose close) => TapCard(
    onTap: () => unawaited(_showClose(close)),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('${close.number}  ·  ${_dayFormat.format(close.day).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('NET ${close.summary.netSalesCents.asLkr}  ·  ${close.summary.billCount} BILLS', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        _differenceText(close.summary.cashUpDifferenceCents, isCounted: close.summary.cashUpAt != null),
      ],
    ),
  );

  Widget _closesPane() => SizedBox(
    width: AppSpacing.listPaneWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PaneHeader(subtitle: 'TAP A DAY FOR ITS Z-REPORT', title: 'Day Closes'),
        Expanded(
          child: ref
              .watch(dayClosesProvider(_range))
              .when(
                data: (List<DayClose> closes) => closes.isEmpty
                    ? const EmptyState(icon: Icons.lock_clock_outlined, message: 'Close the day on the Today screen to keep a Z-report for it.', title: 'No closed days')
                    : ListView.separated(
                        itemBuilder: (BuildContext context, int index) => _closeTile(closes[index]),
                        itemCount: closes.length,
                        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.screenPadding),
                        separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                      ),
                error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'The day closes could not be read from this tablet.', title: 'Something went wrong'),
                loading: () => const Center(child: AppLoader()),
              ),
        ),
      ],
    ),
  );

  Widget _staffRow(StaffCashTotal total) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(total.staffName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${total.counts} ${total.counts == 1 ? 'COUNT' : 'COUNTS'}  ·  OVER ${total.overCents.asLkr}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(
            total.shortCents == 0 ? 'NO SHORTAGE' : '-${total.shortCents.asAmount}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.amount.copyWith(color: total.shortCents == 0 ? AppColors.success : AppColors.danger),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  Widget _cashUpRow(CashUp cashUp) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text(_timeFormat.format(cashUp.createdAt).toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(cashUp.staffName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('COUNTED ${cashUp.countedCents.asLkr}  ·  EXPECTED ${cashUp.expectedCents.asLkr}${cashUp.note.isEmpty ? '' : '  ·  ${cashUp.note}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        _differenceText(cashUp.differenceCents, isCounted: true),
      ],
    ),
  );

  Widget _cashUps(List<CashUp> cashUps) {
    if (cashUps.isEmpty) return const EmptyState(icon: Icons.payments_outlined, message: 'Use Count Cash on the Today screen at the end of each shift.', title: 'No cash counts in this period');
    final List<StaffCashTotal> totals = StaffCashTotal.of(cashUps);
    final int shortCents = totals.fold(0, (int sum, StaffCashTotal total) => sum + total.shortCents);
    final int overCents = totals.fold(0, (int sum, StaffCashTotal total) => sum + total.overCents);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          StatRow(
            children: <Widget>[
              StatTile(label: 'COUNTS', value: '${cashUps.length}'),
              StatTile(label: 'TOTAL SHORT', value: shortCents.asLkr, valueColor: shortCents > 0 ? AppColors.danger : AppColors.textPrimary),
              StatTile(label: 'TOTAL OVER', value: overCents.asLkr),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(label: 'SHORTAGES BY STAFF'),
          for (int index = 0; index < totals.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _staffRow(totals[index])],
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(label: 'EVERY COUNT'),
          for (int index = 0; index < cashUps.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _cashUpRow(cashUps[index])],
        ],
      ),
    );
  }

  Widget _cashUpsPane() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(
        subtitle: _period.label.toUpperCase(),
        title: 'Cash Counts',
        trailing: SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
            child: SegmentedChoice<ReportPeriod>(labelOf: (ReportPeriod period) => period.label, onSelected: (ReportPeriod period) => setState(() => _period = period), options: _periods, selected: _period),
          ),
        ),
      ),
      Expanded(
        child: ref
            .watch(cashUpsProvider(_range))
            .when(
              data: _cashUps,
              error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'The cash counts could not be read from this tablet.', title: 'Something went wrong'),
              loading: () => const Center(child: AppLoader()),
            ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _closesPane(),
          const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
          Expanded(child: _cashUpsPane()),
        ],
      ),
    ),
  );
}
