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
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/payment_period.dart';
import '../../../models/shop.dart';
import '../../../models/shop_payment.dart';
import '../../../models/tablet.dart';

class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key, required this.onOpenShop});

  static const int _recentPayments = 10;

  static final DateFormat _dateFormat = DateFormat('dd MMM yy');
  static final DateFormat _dayFormat = DateFormat('EEEE dd MMMM yyyy');

  final ValueChanged<String> onOpenShop;

  String _reasonOf(Shop shop) => <String>[
    if (shop.isSuspended) 'SUSPENDED',
    if (shop.isOverdue) 'PAYMENT OVERDUE SINCE ${_dateFormat.format(shop.paidUntil!).toUpperCase()}',
    if (!shop.hasProfile) 'NO SHOP DETAILS SYNCED',
    if (shop.isSilent) shop.lastSeen == null ? 'NEVER SYNCED' : 'NO SYNC SINCE ${_dateFormat.format(shop.lastSeen!).toUpperCase()}',
  ].join('  ·  ');

  Widget _attentionTile(Shop shop) => TapCard(
    onTap: () => onOpenShop(shop.id),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(shop.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(_reasonOf(shop), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        const Icon(Icons.chevron_right, color: AppColors.textTertiary, size: AppSpacing.iconTile),
      ],
    ),
  );

  Widget _paymentRow(ShopPayment payment, Map<String, Shop> shopsById) => Padding(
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
              Text(shopsById[payment.shopId]?.displayName ?? 'REMOVED SHOP', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${payment.months} ${payment.months == 1 ? 'MONTH' : 'MONTHS'}  ·  ${payment.method}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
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
  );

  Widget _body(List<Shop> shops, List<Tablet> tablets, List<ShopPayment> payments) {
    final DateTime now = DateTime.now();
    final Map<String, Shop> shopsById = <String, Shop>{for (final Shop shop in shops) shop.id: shop};
    final List<Shop> attention = shops.where((Shop shop) => shop.isSuspended || shop.isOverdue || shop.isSilent || !shop.hasProfile).toList();
    final List<ShopPayment> recent = payments.take(_recentPayments).toList();
    final int collectedCents = payments.where((ShopPayment payment) => payment.createdAt.year == now.year && payment.createdAt.month == now.month).fold(0, (int sum, ShopPayment payment) => sum + payment.amountCents);
    final int feesCents = shops.where((Shop shop) => !shop.isSuspended).fold(0, (int sum, Shop shop) => sum + shop.monthlyFeeCents);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          StatRow(
            children: <Widget>[
              StatTile(label: 'SHOPS', value: '${shops.length}'),
              StatTile(label: 'SYNCED THIS WEEK', value: '${shops.where((Shop shop) => !shop.isSilent).length}', valueColor: AppColors.success),
              StatTile(label: 'TABLETS', value: '${tablets.length}'),
              StatTile(label: 'LOCKED TABLETS', value: '${tablets.where((Tablet tablet) => tablet.isLocked).length}', valueColor: AppColors.danger),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          StatRow(
            children: <Widget>[
              StatTile(label: 'SALES, 30 DAYS', value: shops.fold(0, (int sum, Shop shop) => sum + shop.sales30dCents).asAmount),
              StatTile(label: 'BILLS, 30 DAYS', value: '${shops.fold(0, (int sum, Shop shop) => sum + shop.bills30d)}'),
              StatTile(label: 'COLLECTED THIS MONTH', value: collectedCents.asAmount, valueColor: AppColors.success),
              StatTile(label: 'MONTHLY FEES', value: feesCents.asAmount),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SectionHeader(label: 'NEEDS ATTENTION'),
                    if (attention.isEmpty) const Text('Every shop is paid up, synced this week and active.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                    for (int index = 0; index < attention.length; index++) ...<Widget>[if (index > 0) const SizedBox(height: AppSpacing.sm), _attentionTile(attention[index])],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SectionHeader(label: 'RECENT PAYMENTS'),
                    if (recent.isEmpty) const Text('No subscription payments recorded yet.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                    for (int index = 0; index < recent.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _paymentRow(recent[index], shopsById)],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Shop>> shops = ref.watch(shopsControllerProvider);
    final AsyncValue<List<Tablet>> tablets = ref.watch(tabletsControllerProvider);
    final AsyncValue<List<ShopPayment>> payments = ref.watch(paymentsProvider(PaymentPeriod.twoMonths));
    final Object? error = shops.error ?? tablets.error ?? payments.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: _dayFormat.format(DateTime.now()).toUpperCase(), title: 'Overview'),
        Expanded(
          child: error != null
              ? EmptyState(icon: Icons.cloud_off_outlined, message: problemOf(error), title: 'The overview could not be loaded')
              : shops.hasValue && tablets.hasValue && payments.hasValue
              ? _body(shops.requireValue, tablets.requireValue, payments.requireValue)
              : const Center(child: AppLoader()),
        ),
      ],
    );
  }
}
