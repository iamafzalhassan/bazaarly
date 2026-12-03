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
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../models/cash_movement_kind.dart';
import '../../../models/day_close.dart';
import '../../../models/day_closed_exception.dart';
import '../../../models/day_summary.dart';
import '../../../models/expense.dart';
import '../../../models/payment_method.dart';
import '../../../printing/print_outcome.dart';
import '../../counter/widgets/totals_row.dart';
import '../controller/today_state.dart';
import '../widgets/cash_movement_sheet.dart';
import '../widgets/cash_up_sheet.dart';
import '../widgets/day_close_sheet.dart';
import '../widgets/expense_sheet.dart';
import 'day_history_screen.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  static final DateFormat _dayFormat = DateFormat('EEEE dd MMMM yyyy');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  Future<void> _openSheet(BuildContext context, Widget sheet) => showModalBottomSheet<void>(
    builder: (BuildContext context) => sheet,
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _addExpense(BuildContext context, WidgetRef ref, int amountCents, String category, String note) async {
    try {
      await ref.read(todayControllerProvider.notifier).addExpense(amountCents: amountCents, category: category, note: note);
    } catch (error) {
      if (context.mounted) context.showErrorSnackBar(error is DayClosedException ? error.message : 'The expense could not be saved. Try again.');
      return false;
    }
    return true;
  }

  Future<bool> _cashUp(BuildContext context, WidgetRef ref, int countedCents, String note) async {
    try {
      await ref.read(todayControllerProvider.notifier).cashUp(countedCents: countedCents, note: note);
    } catch (error) {
      if (context.mounted) context.showErrorSnackBar(error is DayClosedException ? error.message : 'The cash count could not be saved. Try again.');
      return false;
    }
    if (context.mounted) context.showSuccessSnackBar('Cash count saved');
    return true;
  }

  Future<bool> _moveCash(BuildContext context, WidgetRef ref, int amountCents, CashMovementKind kind, String note) async {
    try {
      await ref.read(todayControllerProvider.notifier).addCashMovement(amountCents: amountCents, kind: kind, note: note);
    } catch (error) {
      if (context.mounted) context.showErrorSnackBar(error is DayClosedException ? error.message : 'The cash movement could not be saved. Try again.');
      return false;
    }
    return true;
  }

  Future<bool> _closeYesterday(BuildContext context, WidgetRef ref) async {
    final DayClose? close;
    try {
      close = await ref.read(todayControllerProvider.notifier).closeYesterday();
    } catch (_) {
      if (context.mounted) context.showErrorSnackBar('Yesterday could not be closed. Try again.');
      return false;
    }
    if (close != null && context.mounted) {
      context.showBriefSnackBar(
        '${close.number} saved.',
        action: SnackBarAction(label: 'PRINT Z-REPORT', onPressed: () => unawaited(_printClose(context, ref, close!))),
      );
    }
    return true;
  }

  Future<bool> _closeDay(BuildContext context, WidgetRef ref) async {
    final DayClose close;
    try {
      close = await ref.read(todayControllerProvider.notifier).closeDay();
    } on DayClosedException catch (error) {
      if (context.mounted) context.showErrorSnackBar(error.message);
      return false;
    } catch (_) {
      if (context.mounted) context.showErrorSnackBar('The day could not be closed. Try again.');
      return false;
    }
    if (context.mounted) {
      context.showBriefSnackBar(
        '${close.number} saved. Today is locked.',
        action: SnackBarAction(label: 'PRINT Z-REPORT', onPressed: () => unawaited(_printClose(context, ref, close))),
      );
    }
    return true;
  }

  Future<void> _printClose(BuildContext context, WidgetRef ref, DayClose close) async {
    final PrintOutcome outcome = await ref.read(todayControllerProvider.notifier).printClose(close);
    if (!context.mounted) return;
    outcome.isSent ? context.showSuccessSnackBar('${close.number} sent to the printer') : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<void> _reopenDay(BuildContext context, WidgetRef ref) async {
    final bool isConfirmed = await ConfirmDialog.show(
      context,
      cancelLabel: 'Keep Closed',
      confirmLabel: 'Reopen',
      message: 'Sales and cash moves will be allowed again. Close the day again when you finish, so the Z-report includes them.',
      title: 'Reopen Today?',
    );
    if (!isConfirmed || !context.mounted) return;
    try {
      await ref.read(todayControllerProvider.notifier).reopenDay();
    } catch (_) {
      if (context.mounted) context.showErrorSnackBar('The day could not be reopened. Try again.');
      return;
    }
    if (context.mounted) context.showSuccessSnackBar('Today is open again');
  }

  Future<void> _openHistory(BuildContext context) => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => const DayHistoryScreen()));

  Future<void> _sendSummary(BuildContext context, WidgetRef ref) async {
    final bool isOpened = await ref.read(todayControllerProvider.notifier).sendSummary();
    if (!isOpened && context.mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  String _countResult(int differenceCents) => switch (differenceCents) {
    0 => 'drawer matched',
    > 0 => '${differenceCents.asLkr} over',
    _ => '${(-differenceCents).asLkr} short',
  };

  String _methodLabel(PaymentMethod method) => method == PaymentMethod.credit ? 'Sold on Credit' : method.label;

  Widget _closeRow(BuildContext context, WidgetRef ref, TodayState today) {
    final DayClose? close = today.close;
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.history, size: AppSpacing.iconButton),
            label: const Text('Day History', maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: () => unawaited(_openHistory(context)),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        if (today.isClosed && close != null) ...<Widget>[
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.print_outlined, size: AppSpacing.iconButton),
              label: const Text('Print Z-Report', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => unawaited(_printClose(context, ref, close)),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: FilledButton(
              onPressed: () => unawaited(_reopenDay(context, ref)),
              child: const Text('Reopen Day', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ] else
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.lock_clock_outlined, size: AppSpacing.iconButton),
              label: const Text('Close Day', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: () => unawaited(_openSheet(context, DayCloseSheet(onClose: () => _closeDay(context, ref), summary: today.summary))),
            ),
          ),
      ],
    );
  }

  Widget _summaryPane(BuildContext context, WidgetRef ref, TodayState today) {
    final DaySummary summary = today.summary;
    final DayClose? close = today.close;
    final DateTime? cashUpAt = summary.cashUpAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: _dayFormat.format(summary.day).toUpperCase(), title: 'Today'),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (today.isClosed && close != null) ...<Widget>[
                  Text(
                    '${close.number} CLOSED AT ${_timeFormat.format(close.createdAt).toUpperCase()} BY ${close.staffName}. NO MORE SALES OR CASH MOVES TODAY.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.errorHint,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (today.lateBills > 0) ...<Widget>[
                  Text(
                    '${today.lateBills} ${today.lateBills == 1 ? 'BILL' : 'BILLS'} FROM ANOTHER TABLET ARRIVED AFTER THE CLOSE. REOPEN AND CLOSE AGAIN SO THE Z-REPORT INCLUDES THEM.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.errorHint,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (today.unclosedYesterday case final DaySummary yesterday) ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text('${_dayFormat.format(yesterday.day).toUpperCase()} WAS NOT CLOSED. CLOSE IT SO ITS Z-REPORT IS KEPT.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      SizedBox(
                        width: AppSpacing.actionButtonWidth,
                        child: OutlinedButton(
                          onPressed: () => unawaited(_openSheet(context, DayCloseSheet(onClose: () => _closeYesterday(context, ref), summary: yesterday))),
                          child: const Text('Close Yesterday', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                StatRow(
                  children: <Widget>[
                    StatTile(label: 'NET SALES', value: summary.netSalesCents.asLkr),
                    StatTile(label: 'BILLS', value: '${summary.billCount}'),
                    StatTile(label: 'RETURNS', value: summary.returnsCents.asLkr, valueColor: summary.returnsCents > 0 ? AppColors.danger : AppColors.textPrimary),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(label: 'MONEY IN BY METHOD'),
                if (summary.byMethod.isEmpty) const Text('No payments yet today.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                for (final PaymentMethod method in PaymentMethod.values)
                  if (summary.byMethod.containsKey(method)) ...<Widget>[TotalsRow(cents: summary.byMethod[method] ?? 0, label: _methodLabel(method)), const SizedBox(height: AppSpacing.sm)],
                SizedBox(height: summary.byMethod.isEmpty ? AppSpacing.xl : AppSpacing.lg),
                const SectionHeader(label: 'CASH DRAWER'),
                if (summary.floatCents > 0) ...<Widget>[TotalsRow(cents: summary.floatCents, label: 'Opening Float'), const SizedBox(height: AppSpacing.sm)],
                TotalsRow(cents: summary.byMethod[PaymentMethod.cash] ?? 0, label: 'Cash Taken'),
                const SizedBox(height: AppSpacing.sm),
                if (summary.cashInCents > 0) ...<Widget>[TotalsRow(cents: summary.cashInCents, label: 'Cash In'), const SizedBox(height: AppSpacing.sm)],
                if (summary.cashOutCents > 0) ...<Widget>[TotalsRow(cents: -summary.cashOutCents, label: 'Cash Out'), const SizedBox(height: AppSpacing.sm)],
                if (summary.supplierCashCents > 0) ...<Widget>[TotalsRow(cents: -summary.supplierCashCents, label: 'Paid to Suppliers'), const SizedBox(height: AppSpacing.sm)],
                TotalsRow(cents: -summary.expensesCents, label: 'Expenses Paid Out'),
                const SizedBox(height: AppSpacing.md),
                const DottedDivider(),
                const SizedBox(height: AppSpacing.md),
                TotalsRow(cents: summary.expectedCashCents, isBold: true, label: 'Should Be in the Drawer'),
                if (cashUpAt != null) const SizedBox(height: AppSpacing.sm),
                if (cashUpAt != null)
                  Text(
                    'Counted ${summary.cashCountedCents.asLkr} at ${_timeFormat.format(cashUpAt).toUpperCase()}, ${_countResult(summary.cashUpDifferenceCents)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: summary.cashUpDifferenceCents == 0 ? AppTextStyles.listSecondary : AppTextStyles.errorHint,
                  ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton(
                        onPressed: today.isClosed ? null : () => unawaited(_openSheet(context, CashUpSheet(expectedCents: summary.expectedCashCents, onSave: (int countedCents, String note) => _cashUp(context, ref, countedCents, note)))),
                        child: const Text('Count Cash', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: today.isClosed ? null : () => unawaited(_openSheet(context, CashMovementSheet(onSave: (int amountCents, CashMovementKind kind, String note) => _moveCash(context, ref, amountCents, kind, note)))),
                        child: const Text('Float or Cash In/Out', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => unawaited(_sendSummary(context, ref)),
                        child: const Text('Send Summary on WhatsApp', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _closeRow(context, ref, today),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _expenseRow(Expense expense) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding, vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(expense.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                expense.note.isEmpty ? _timeFormat.format(expense.createdAt).toUpperCase() : '${_timeFormat.format(expense.createdAt).toUpperCase()}  ·  ${expense.note}',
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
          child: Text(expense.amountCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  Widget _expensesPane(BuildContext context, WidgetRef ref, TodayState today) => Container(
    color: AppColors.surfaceSunken,
    width: AppSpacing.cartPaneWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: '${today.summary.expensesCents.asLkr} PAID OUT', title: 'Expenses'),
        Expanded(
          child: today.expenses.isEmpty
              ? const EmptyState(icon: Icons.local_cafe_outlined, message: 'Tea, porters, three-wheelers. Record cash taken from the drawer so the count matches.', title: 'No expenses today')
              : ListView.separated(
                  itemBuilder: (BuildContext context, int index) => _expenseRow(today.expenses[index]),
                  itemCount: today.expenses.length,
                  separatorBuilder: (BuildContext context, int index) => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
                    child: DottedDivider(color: AppColors.divider),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: FilledButton.icon(
            icon: const Icon(Icons.add, size: AppSpacing.iconButton),
            label: const Text('Add Expense', maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: today.isClosed ? null : () => unawaited(_openSheet(context, ExpenseSheet(onAdd: (int amountCents, String category, String note) => _addExpense(context, ref, amountCents, category, note)))),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => _DayRolloverListener(
    child: ref
        .watch(todayControllerProvider)
        .when(
          data: (TodayState today) => Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _summaryPane(context, ref, today)),
              const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
              _expensesPane(context, ref, today),
            ],
          ),
          error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'The day summary could not be read from this tablet.', title: 'Something went wrong'),
          loading: () => const Center(child: AppLoader()),
        ),
  );
}

class _DayRolloverListener extends ConsumerStatefulWidget {
  const _DayRolloverListener({required this.child});

  final Widget child;

  @override
  ConsumerState<_DayRolloverListener> createState() => _DayRolloverListenerState();
}

class _DayRolloverListenerState extends ConsumerState<_DayRolloverListener> {
  late final AppLifecycleListener _lifecycle;

  void _reloadIfDayChanged() {
    if (mounted) ref.read(todayControllerProvider.notifier).reloadIfDayChanged();
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _reloadIfDayChanged);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _reloadIfDayChanged());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
