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
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/consignment_statement.dart';
import '../../../models/report_period.dart';
import '../../../models/supplier.dart';
import '../../counter/widgets/totals_row.dart';
import '../providers/purchasing_providers.dart';

class ConsignmentStatementSheet extends ConsumerStatefulWidget {
  const ConsignmentStatementSheet({super.key, required this.supplier});

  final Supplier supplier;

  @override
  ConsumerState<ConsignmentStatementSheet> createState() => _ConsignmentStatementSheetState();
}

class _ConsignmentStatementSheetState extends ConsumerState<ConsignmentStatementSheet> {
  static const List<ReportPeriod> _periods = <ReportPeriod>[ReportPeriod.month, ReportPeriod.year];

  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');

  ReportPeriod _period = ReportPeriod.month;

  ReportRange get _range => ReportRange.of(_period, DateTime.now());

  String get _periodLabel => '${_dayFormat.format(_range.from)} to ${_dayFormat.format(_range.lastDay)}';

  Future<void> _send(ConsignmentStatement statement) async {
    final bool isOpened = await ref.read(suppliersControllerProvider.notifier).sendStatement(widget.supplier, statement, _periodLabel);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Widget _lineRow(ConsignmentStatementLine line) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(line.itemName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'IN ${line.receivedMilli.asQuantity}  ·  SOLD ${line.soldMilli.asQuantity}  ·  BACK ${line.returnedMilli.asQuantity}  ·  LEFT ${line.remainingMilli.asQuantity} ${line.unitName}',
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
          child: Text(line.soldCents.asAmount, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  Widget _statement(ConsignmentStatement statement) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      if (statement.lines.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Text('No consignment stock moved in this period.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
      for (int index = 0; index < statement.lines.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _lineRow(statement.lines[index])],
      const SizedBox(height: AppSpacing.md),
      const DottedDivider(),
      const SizedBox(height: AppSpacing.md),
      TotalsRow(cents: statement.soldCents, label: 'Sold, Owed at Cost'),
      const SizedBox(height: AppSpacing.sm),
      TotalsRow(cents: -statement.paidCents, label: 'Paid in This Period'),
      const SizedBox(height: AppSpacing.sm),
      TotalsRow(cents: statement.balanceCents, isBold: true, label: 'You Owe Now'),
      const SizedBox(height: AppSpacing.lg),
      SheetActions(
        primary: FilledButton(
          onPressed: widget.supplier.phone.isEmpty ? null : () => unawaited(_send(statement)),
          child: const Text('Send on WhatsApp', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        secondary: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Consignment Statement  ·  ${widget.supplier.name}',
      children: <Widget>[
        SegmentedChoice<ReportPeriod>(labelOf: (ReportPeriod period) => period.label, onSelected: (ReportPeriod period) => setState(() => _period = period), options: _periods, selected: _period),
        const SizedBox(height: AppSpacing.sm),
        Text(_periodLabel.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        ref
            .watch(consignmentStatementProvider((range: _range, supplierId: widget.supplier.id)))
            .when(
              data: _statement,
              error: (Object error, StackTrace stackTrace) => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text('The statement could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
              ),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(child: AppLoader()),
              ),
            ),
      ],
    ),
  );
}
