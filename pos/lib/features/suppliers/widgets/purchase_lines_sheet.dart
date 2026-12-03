import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../models/purchase.dart';
import '../../../models/purchase_line.dart';
import '../../counter/widgets/totals_row.dart';
import '../providers/purchasing_providers.dart';

class PurchaseLinesSheet extends ConsumerWidget {
  const PurchaseLinesSheet({super.key, required this.supplierName, required this.purchase});

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  final String supplierName;

  final Purchase purchase;

  Widget _lineRow(PurchaseLine line, int index) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.indexColumn,
          child: Text('${index + 1}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(line.itemName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${line.qtyMilli.asQuantity} ${line.unitName}  ×  ${line.unitCostCents.asAmount}${_batchLabel(line)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(line.totalCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  String _batchLabel(PurchaseLine line) {
    final DateTime? expiry = line.expiry;
    return '${line.batch.isEmpty ? '' : '  ·  BATCH ${line.batch}'}${expiry == null ? '' : '  ·  EXP ${_dateFormat.format(expiry).toUpperCase()}'}';
  }

  Widget _lines(List<PurchaseLine> lines) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (int index = 0; index < lines.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _lineRow(lines[index], index)],
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.lg),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              purchase.isDebitNote ? (purchase.invoiceNo.isEmpty ? 'Goods Sent Back to $supplierName' : 'Debit Note ${purchase.invoiceNo}') : (purchase.invoiceNo.isEmpty ? 'Invoice from $supplierName' : 'Invoice ${purchase.invoiceNo}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.sectionHeading,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text('${_dateFormat.format(purchase.createdAt).toUpperCase()}  ·  $supplierName${purchase.isConsignment ? '  ·  ON CONSIGNMENT' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            const SizedBox(height: AppSpacing.sm),
            const DottedDivider(),
            ref
                .watch(purchaseLinesProvider(purchase.id))
                .when(
                  data: _lines,
                  error: (Object error, StackTrace stackTrace) => const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Text('The invoice lines could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                  ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Center(child: AppLoader()),
                  ),
                ),
            const DottedDivider(),
            const SizedBox(height: AppSpacing.md),
            if (purchase.hasExtras) ...<Widget>[
              TotalsRow(cents: purchase.linesCents, label: 'Lines'),
              const SizedBox(height: AppSpacing.sm),
              if (purchase.discountCents != 0) ...<Widget>[TotalsRow(cents: -purchase.discountCents, label: 'Invoice Discount'), const SizedBox(height: AppSpacing.sm)],
              if (purchase.vatCents != 0) ...<Widget>[TotalsRow(cents: purchase.vatCents, label: 'VAT on Invoice'), const SizedBox(height: AppSpacing.sm)],
              if (purchase.freightCents != 0) ...<Widget>[TotalsRow(cents: purchase.freightCents, label: 'Freight and Transport'), const SizedBox(height: AppSpacing.sm)],
            ],
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(purchase.isDebitNote ? 'TAKEN OFF WHAT YOU OWE' : 'INVOICE TOTAL', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(purchase.totalCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.totalsValueBold),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const DottedDivider(),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    ),
  );
}
