import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../models/payment_period.dart';
import '../../../models/shop.dart';
import '../../../models/shop_payment.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key, required this.onOpenShop});

  final ValueChanged<String> onOpenShop;

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yy');

  PaymentPeriod _period = PaymentPeriod.month;

  Widget _row(ShopPayment payment, String shopName) => InkWell(
    onTap: () => widget.onOpenShop(payment.shopId),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: AppSpacing.dateColumn,
            child: Text(_dateFormat.format(payment.createdAt).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(shopName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${payment.months} ${payment.months == 1 ? 'MONTH' : 'MONTHS'}  ·  ${payment.method}  ·  PAID TO ${_dateFormat.format(payment.paidUntil).toUpperCase()}${payment.note.isEmpty ? '' : '  ·  ${payment.note}'}',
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
            child: Text(payment.amountCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
          ),
        ],
      ),
    ),
  );

  Widget _body(List<ShopPayment> payments, Map<String, Shop> shopsById) {
    final List<ShopPayment> visible = payments;
    final int totalCents = visible.fold(0, (int sum, ShopPayment payment) => sum + payment.amountCents);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
          child: StatRow(
            children: <Widget>[
              StatTile(label: 'COLLECTED', value: totalCents.asAmount, valueColor: AppColors.success),
              StatTile(label: 'PAYMENTS', value: '${visible.length}'),
              StatTile(label: 'SHOPS THAT PAID', value: '${visible.map((ShopPayment payment) => payment.shopId).toSet().length}'),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const EmptyState(icon: Icons.payments_outlined, message: 'Record a payment from a shop on the Shops screen.', title: 'No payments in this period')
              : ListView.separated(
                  itemBuilder: (BuildContext context, int index) => _row(visible[index], shopsById[visible[index].shopId]?.displayName ?? 'REMOVED SHOP'),
                  itemCount: visible.length,
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
                  separatorBuilder: (BuildContext context, int index) => const DottedDivider(color: AppColors.divider),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, Shop> shopsById = <String, Shop>{for (final Shop shop in ref.watch(shopsControllerProvider).valueOrNull ?? <Shop>[]) shop.id: shop};
    final List<ShopPayment> visible = ref.watch(paymentsProvider(_period)).valueOrNull ?? <ShopPayment>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(
          subtitle: _period.label.toUpperCase(),
          title: 'Payments',
          trailing: SizedBox(
            width: AppSpacing.actionButtonWidth,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.download_outlined, size: AppSpacing.iconButton),
              label: const Text('Export CSV', maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: visible.isEmpty ? null : () => ref.read(paymentsControllerProvider.notifier).exportPayments(visible, shopsById, _period.label),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
              child: SegmentedChoice<PaymentPeriod>(labelOf: (PaymentPeriod period) => period.label, onSelected: (PaymentPeriod period) => setState(() => _period = period), options: PaymentPeriod.values, selected: _period),
            ),
          ),
        ),
        Expanded(
          child: ref
              .watch(paymentsProvider(_period))
              .when(
                data: (List<ShopPayment> payments) => _body(payments, shopsById),
                error: (Object error, StackTrace stackTrace) => EmptyState(icon: Icons.cloud_off_outlined, message: problemOf(error), title: 'Payments could not be loaded'),
                loading: () => const Center(child: AppLoader()),
              ),
        ),
      ],
    );
  }
}
