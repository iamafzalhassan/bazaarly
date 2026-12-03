import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/day_close.dart';
import '../../../models/day_summary.dart';
import '../../../models/payment_method.dart';
import '../../counter/widgets/totals_row.dart';

class DayCloseSheet extends StatefulWidget {
  const DayCloseSheet({super.key, this.close, this.onClose, this.onPrint, this.onSend, required this.summary});

  final DayClose? close;

  final Future<bool> Function()? onClose;
  final Future<void> Function()? onPrint;
  final Future<void> Function()? onSend;

  final DaySummary summary;

  @override
  State<DayCloseSheet> createState() => _DayCloseSheetState();
}

class _DayCloseSheetState extends State<DayCloseSheet> {
  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  bool _isSaving = false;

  Future<void> _confirm(Future<bool> Function() onClose) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final bool isDone = await onClose();
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSaving = false);
  }

  Widget _gap() => const SizedBox(height: AppSpacing.sm);

  Widget _countRow(String label, int count) => Row(
    children: <Widget>[
      Expanded(
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.label),
      ),
      const SizedBox(width: AppSpacing.md),
      Text('$count', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.totalsValue),
    ],
  );

  Widget _countResult(DaySummary summary) {
    final DateTime? cashUpAt = summary.cashUpAt;
    if (cashUpAt == null) {
      return const Text('The cash has not been counted today. Count it first so the Z-report shows over or short.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint);
    }
    final int difference = summary.cashUpDifferenceCents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text('Counted ${summary.cashCountedCents.asLkr} at ${_timeFormat.format(cashUpAt).toUpperCase()} against ${summary.cashUpExpectedCents.asLkr}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.label),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              difference == 0 ? 'MATCHED' : '${difference.abs().asLkr} ${difference > 0 ? 'OVER' : 'SHORT'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.totalsValueBold.copyWith(color: difference == 0 ? AppColors.success : AppColors.danger),
            ),
          ],
        ),
        if (summary.cashUpExpectedCents != summary.expectedCashCents) ...<Widget>[
          _gap(),
          const Text('Cash moved after the count, so the drawer should now differ. Count again before closing.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
        ],
      ],
    );
  }

  Widget _actions() {
    final Future<bool> Function()? onClose = widget.onClose;
    final Future<void> Function()? onPrint = widget.onPrint;
    final Future<void> Function()? onSend = widget.onSend;
    if (onClose != null) {
      return SheetActions(
        primary: FilledButton(
          onPressed: _isSaving ? null : () => unawaited(_confirm(onClose)),
          child: _isSaving ? const AppLoader(color: AppColors.textSecondary) : const Text('Close Day', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        secondary: OutlinedButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
    }
    return SheetActions(
      primary: FilledButton.icon(
        icon: const Icon(Icons.print_outlined, size: AppSpacing.iconButton),
        label: const Text('Print Z-Report', maxLines: 1, overflow: TextOverflow.ellipsis),
        onPressed: onPrint == null ? null : () => unawaited(onPrint()),
      ),
      secondary: OutlinedButton(
        onPressed: onSend == null ? null : () => unawaited(onSend()),
        child: const Text('WhatsApp', maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DaySummary summary = widget.summary;
    final DayClose? close = widget.close;
    return SingleChildScrollView(
      child: SheetFrame(
        title: close == null ? 'Close ${_dayFormat.format(summary.day).toUpperCase()}' : '${close.number}  ·  ${_dayFormat.format(close.day).toUpperCase()}',
        children: <Widget>[
          if (close != null) ...<Widget>[
            Text('CLOSED AT ${_timeFormat.format(close.createdAt).toUpperCase()} BY ${close.staffName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
            const SizedBox(height: AppSpacing.md),
          ],
          TotalsRow(cents: summary.salesCents, label: 'Sold'),
          _gap(),
          TotalsRow(cents: -summary.returnsCents, label: 'Returns'),
          _gap(),
          TotalsRow(cents: summary.netSalesCents, isBold: true, label: 'Net Sales'),
          _gap(),
          _countRow('Bills', summary.billCount),
          const SizedBox(height: AppSpacing.md),
          const DottedDivider(),
          const SizedBox(height: AppSpacing.md),
          for (final PaymentMethod method in PaymentMethod.values)
            if (summary.byMethod.containsKey(method)) ...<Widget>[TotalsRow(cents: summary.byMethod[method] ?? 0, label: method == PaymentMethod.credit ? 'Sold on Credit' : method.label), _gap()],
          const SizedBox(height: AppSpacing.md),
          const DottedDivider(),
          const SizedBox(height: AppSpacing.md),
          if (summary.floatCents > 0) ...<Widget>[TotalsRow(cents: summary.floatCents, label: 'Opening Float'), _gap()],
          TotalsRow(cents: summary.byMethod[PaymentMethod.cash] ?? 0, label: 'Cash Taken'),
          _gap(),
          if (summary.cashInCents > 0) ...<Widget>[TotalsRow(cents: summary.cashInCents, label: 'Cash In'), _gap()],
          if (summary.cashOutCents > 0) ...<Widget>[TotalsRow(cents: -summary.cashOutCents, label: 'Cash Out'), _gap()],
          if (summary.supplierCashCents > 0) ...<Widget>[TotalsRow(cents: -summary.supplierCashCents, label: 'Paid to Suppliers'), _gap()],
          if (summary.expensesCents > 0) ...<Widget>[TotalsRow(cents: -summary.expensesCents, label: 'Expenses Paid Out'), _gap()],
          TotalsRow(cents: summary.expectedCashCents, isBold: true, label: 'Should Be in the Drawer'),
          _gap(),
          _countResult(summary),
          if (close == null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            const Text('Closing locks today. No more sales, expenses or cash moves until a manager reopens it.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
          ],
          const SizedBox(height: AppSpacing.lg),
          _actions(),
        ],
      ),
    );
  }
}
