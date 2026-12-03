import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/app_theme.dart';
import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/info_row.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/day_sales.dart';
import '../../../models/shop.dart';
import '../../../models/shop_payment.dart';
import '../../../models/shop_status.dart';
import '../../../models/tablet.dart';
import '../controller/shops_controller.dart';
import '../widgets/account_sheet.dart';
import '../widgets/payment_sheet.dart';
import 'shop_filter.dart';

class ShopsScreen extends ConsumerStatefulWidget {
  const ShopsScreen({super.key, this.initialShopId});

  final String? initialShopId;

  @override
  ConsumerState<ShopsScreen> createState() => _ShopsScreenState();
}

class _ShopsScreenState extends ConsumerState<ShopsScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yy');
  static final DateFormat _dayFormat = DateFormat('EEE dd MMM');
  static final DateFormat _timeFormat = DateFormat('dd MMM yy h:mm a');

  final TextEditingController _searchController = TextEditingController();

  bool _isWorking = false;

  ShopFilter _filter = ShopFilter.all;

  late String? _selectedId = widget.initialShopId;

  void _refresh(String _) => setState(() {});

  String _packLabel(String pack) => pack.replaceAllMapped(RegExp('([a-z])([A-Z])'), (Match match) => '${match[1]} ${match[2]}').toUpperCase();

  String _paidLabel(Shop shop) {
    if (shop.isSuspended) return 'SUSPENDED';
    final DateTime? until = shop.paidUntil;
    if (until == null) return shop.monthlyFeeCents > 0 ? 'NEVER PAID' : 'NO FEE SET';
    return shop.isOverdue ? 'OVERDUE' : 'PAID TO ${_dateFormat.format(until).toUpperCase()}';
  }

  Color _paidColor(Shop shop) => shop.isSuspended || shop.isOverdue || (shop.paidUntil == null && shop.monthlyFeeCents > 0) ? AppColors.danger : AppColors.success;

  Future<void> _recordPayment(Shop shop) {
    final String requestId = ref.read(shopsControllerProvider.notifier).newRequestId();
    return showModalBottomSheet<void>(
      builder: (BuildContext context) => PaymentSheet(onRecord: (int amountCents, String method, int months, String note) => _confirmPayment(shop, amountCents, method, months, note, requestId), shop: shop),
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      context: context,
      isScrollControlled: true,
    );
  }

  Future<bool> _confirmPayment(Shop shop, int amountCents, String method, int months, String note, String requestId) async {
    final String? problem = await ref.read(shopsControllerProvider.notifier).recordPayment(shop, amountCents: amountCents, method: method, months: months, note: note, requestId: requestId);
    if (!mounted) return problem == null;
    problem == null ? context.showSuccessSnackBar('${amountCents.asLkr} recorded for ${shop.displayName}') : context.showErrorSnackBar(problem);
    return problem == null;
  }

  Future<void> _editPlan(Shop shop) => showModalBottomSheet<void>(
    builder: (BuildContext context) => AccountSheet(onSave: (int monthlyFeeCents, String note, String plan) => _savePlan(shop, monthlyFeeCents, note, plan), shop: shop),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _savePlan(Shop shop, int monthlyFeeCents, String note, String plan) async {
    final String? problem = await ref.read(shopsControllerProvider.notifier).savePlan(shop, monthlyFeeCents: monthlyFeeCents, note: note, plan: plan);
    if (!mounted) return problem == null;
    problem == null ? context.showSuccessSnackBar('Plan saved for ${shop.displayName}') : context.showErrorSnackBar(problem);
    return problem == null;
  }

  Future<void> _toggleSuspended(Shop shop) async {
    final bool isSuspending = !shop.isSuspended;
    final bool isConfirmed = await ConfirmDialog.show(
      context,
      cancelLabel: 'Cancel',
      confirmLabel: isSuspending ? 'Suspend Shop' : 'Reactivate',
      isDanger: isSuspending,
      message: isSuspending
          ? 'Every tablet of ${shop.displayName} stops syncing until you reactivate it. The tablets keep selling offline and nothing is deleted.'
          : 'The tablets of ${shop.displayName} sync again the next time they go online.',
      title: isSuspending ? 'Suspend ${shop.displayName}?' : 'Reactivate ${shop.displayName}?',
    );
    if (!isConfirmed || !mounted) return;
    setState(() => _isWorking = true);
    final String? problem = await ref.read(shopsControllerProvider.notifier).setStatus(shop, isSuspending ? ShopStatus.suspended : ShopStatus.active);
    if (!mounted) return;
    setState(() => _isWorking = false);
    problem == null ? context.showSuccessSnackBar(isSuspending ? '${shop.displayName} suspended' : '${shop.displayName} is active again') : context.showErrorSnackBar(problem);
  }

  Future<void> _toggleTablet(Tablet tablet) async {
    if (!tablet.isAdminLocked) {
      final bool isConfirmed = await ConfirmDialog.show(
        context,
        cancelLabel: 'Cancel',
        confirmLabel: 'Lock Tablet',
        isDanger: true,
        message: '${tablet.name} stops working the next time it goes online and can no longer send data. The shop owner cannot unlock it.',
        title: 'Lock ${tablet.name}?',
      );
      if (!isConfirmed || !mounted) return;
    }
    final String? problem = await ref.read(tabletsControllerProvider.notifier).setLocked(tablet, isLocked: !tablet.isAdminLocked);
    if (!mounted) return;
    problem == null ? context.showSuccessSnackBar(tablet.isAdminLocked ? '${tablet.name} unlocked' : '${tablet.name} locked') : context.showErrorSnackBar(problem);
  }

  Widget _tile(Shop shop) => TapCard(
    onTap: () => setState(() => _selectedId = shop.id),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                shop.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: shop.id == _selectedId ? AppTextStyles.listPrimary.copyWith(color: AppColors.primary) : AppTextStyles.listPrimary,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(shop.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(
            _paidLabel(shop),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.overline.copyWith(color: _paidColor(shop)),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );

  Widget _listPane(List<Shop> shops) {
    final List<Shop> visible = shops.where((Shop shop) => _filter.accepts(shop) && shop.matches(_searchController.text)).toList();
    return SizedBox(
      width: AppSpacing.listPaneWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaneHeader(
            subtitle: '${shops.length} SHOPS',
            title: 'Shops',
            trailing: SizedBox(
              width: AppSpacing.actionButtonWidth,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.download_outlined, size: AppSpacing.iconButton),
                label: const Text('Export CSV', maxLines: 1, overflow: TextOverflow.ellipsis),
                onPressed: visible.isEmpty ? null : () => ref.read(shopsControllerProvider.notifier).exportShops(visible),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
            child: AppTextField(
              controller: _searchController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Search Name, Email or Phone',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
            child: SegmentedChoice<ShopFilter>(labelOf: (ShopFilter filter) => filter.label, onSelected: (ShopFilter filter) => setState(() => _filter = filter), options: ShopFilter.values, selected: _filter),
          ),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(
                    icon: shops.isEmpty ? Icons.storefront_outlined : Icons.search_off_outlined,
                    message: shops.isEmpty ? 'Shops appear here once they create an account on a tablet.' : 'Nothing matches that search.',
                    title: shops.isEmpty ? 'No shops yet' : 'No matching shops',
                  )
                : ListView.separated(
                    itemBuilder: (BuildContext context, int index) => _tile(visible[index]),
                    itemCount: visible.length,
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
                    separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _rows(List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (int index = 0; index < rows.length; index++) ...<Widget>[if (index > 0) const SizedBox(height: AppSpacing.sm), rows[index]],
    ],
  );

  Widget _tabletRow(Tablet tablet) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(tablet.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${tablet.isLocked ? '${tablet.lockLabel}  ·  ' : ''}LAST SEEN ${_timeFormat.format(tablet.lastSeen).toUpperCase()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tablet.isLocked ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: () => unawaited(_toggleTablet(tablet)),
            style: tablet.isAdminLocked ? null : AppTheme.dangerButton,
            child: Text(tablet.isAdminLocked ? 'Unlock' : 'Lock Tablet', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    ),
  );

  Widget _dayRow(DaySales day) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text(_dayFormat.format(day.day).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Text('${day.bills} ${day.bills == 1 ? 'BILL' : 'BILLS'}${day.returnsCents > 0 ? '  ·  RETURNS ${day.returnsCents.asAmount}' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(day.netCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  Widget _paymentRow(ShopPayment payment) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.dateColumn,
          child: Text(_dateFormat.format(payment.createdAt).toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ),
        Expanded(
          child: Text(
            '${payment.months} ${payment.months == 1 ? 'MONTH' : 'MONTHS'}  ·  ${payment.method}  ·  TO ${_dateFormat.format(payment.paidUntil).toUpperCase()}${payment.note.isEmpty ? '' : '  ·  ${payment.note}'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.listSecondary,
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

  Widget _divided(List<Widget> rows, String emptyMessage) => rows.isEmpty
      ? Text(emptyMessage, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int index = 0; index < rows.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), rows[index]],
          ],
        );

  Widget _detailPane(Shop shop) {
    final List<Tablet> tablets = (ref.watch(tabletsControllerProvider).valueOrNull ?? <Tablet>[]).where((Tablet tablet) => tablet.shopId == shop.id).toList();
    final List<ShopPayment> payments = ref.watch(shopPaymentsProvider(shop.id)).valueOrNull ?? <ShopPayment>[];
    final DateTime? lastSeen = shop.lastSeen;
    final DateTime? paidUntil = shop.paidUntil;
    final DateTime? lastSignInAt = shop.lastSignInAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: shop.email, title: shop.displayName),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (shop.isSuspended) ...<Widget>[
                  const Text('THIS SHOP IS SUSPENDED. ITS TABLETS SELL OFFLINE BUT CANNOT SYNC.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                  const SizedBox(height: AppSpacing.md),
                ],
                StatRow(
                  children: <Widget>[
                    StatTile(label: 'SALES, ${ShopsController.salesDays} DAYS', value: shop.sales30dCents.asAmount),
                    StatTile(label: 'BILLS, ${ShopsController.salesDays} DAYS', value: '${shop.bills30d}'),
                    StatTile(label: 'TABLETS', value: shop.lockedTablets > 0 ? '${shop.tablets}  ·  ${shop.lockedTablets} LOCKED' : '${shop.tablets}'),
                    StatTile(label: 'LAST SYNC', value: lastSeen == null ? 'NEVER' : _dateFormat.format(lastSeen).toUpperCase(), valueColor: shop.isSilent ? AppColors.danger : AppColors.textPrimary),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isWorking ? null : () => unawaited(_toggleSuspended(shop)),
                        style: shop.isSuspended ? null : AppTheme.dangerButton,
                        child: Text(shop.isSuspended ? 'Reactivate Shop' : 'Suspend Shop', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isWorking ? null : () => unawaited(_editPlan(shop)),
                        child: const Text('Edit Plan', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isWorking ? null : () => unawaited(_recordPayment(shop)),
                        child: const Text('Record Payment', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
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
                          const SectionHeader(label: 'SUBSCRIPTION'),
                          _rows(<Widget>[
                            InfoRow(label: 'Status', value: shop.status.label.toUpperCase(), valueColor: shop.isSuspended ? AppColors.danger : AppColors.success),
                            InfoRow(label: 'Plan', value: shop.plan),
                            InfoRow(label: 'Monthly Fee', value: shop.monthlyFeeCents > 0 ? shop.monthlyFeeCents.asLkr : 'NO FEE SET'),
                            InfoRow(label: 'Paid Until', value: paidUntil == null ? 'NOT PAID YET' : _dateFormat.format(paidUntil).toUpperCase(), valueColor: _paidColor(shop)),
                            if (shop.note.isNotEmpty) InfoRow(label: 'Note', value: shop.note),
                          ]),
                          const SizedBox(height: AppSpacing.xl),
                          const SectionHeader(label: 'SHOP DETAILS'),
                          _rows(<Widget>[
                            InfoRow(label: 'Address', value: shop.address.isEmpty ? 'NOT SET' : shop.address),
                            InfoRow(label: 'Phones', value: shop.phones.isEmpty ? 'NOT SET' : shop.phones.join('  ·  ')),
                            InfoRow(label: 'Bill Prefix', value: shop.invoicePrefix.isEmpty ? 'NOT SET' : shop.invoicePrefix),
                            InfoRow(label: 'Tax', value: shop.taxMode.isEmpty ? 'NOT SET' : shop.taxMode.toUpperCase()),
                            if (shop.tin.isNotEmpty) InfoRow(label: 'TIN', value: shop.tin),
                            if (shop.vatNumber.isNotEmpty) InfoRow(label: 'VAT Number', value: shop.vatNumber),
                            InfoRow(label: 'Trade Packs', value: shop.tradePacks.isEmpty ? 'NONE' : shop.tradePacks.map(_packLabel).join(', ')),
                            InfoRow(label: 'Joined', value: _dateFormat.format(shop.joinedAt).toUpperCase()),
                            InfoRow(label: 'Last Sign In', value: lastSignInAt == null ? 'NEVER' : _timeFormat.format(lastSignInAt).toUpperCase()),
                            InfoRow(label: 'Records Synced', value: '${shop.records}'),
                          ]),
                          const SizedBox(height: AppSpacing.xl),
                          const SectionHeader(label: 'PAYMENTS'),
                          _divided(<Widget>[for (final ShopPayment payment in payments) _paymentRow(payment)], 'No payments recorded for this shop.'),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const SectionHeader(label: 'TABLETS'),
                          _divided(<Widget>[for (final Tablet tablet in tablets) _tabletRow(tablet)], 'No tablet has synced for this shop yet.'),
                          const SizedBox(height: AppSpacing.xl),
                          const SectionHeader(label: 'SALES BY DAY, LAST ${ShopsController.salesDays} DAYS'),
                          ref
                              .watch(shopSalesProvider(shop.id))
                              .when(
                                data: (List<DaySales> days) => _divided(<Widget>[for (final DaySales day in days) _dayRow(day)], 'No sales synced in the last ${ShopsController.salesDays} days.'),
                                error: (Object error, StackTrace stackTrace) => Text(problemOf(error), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                                loading: () => const Center(child: AppLoader()),
                              ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _layout(List<Shop> shops) {
    final Shop? selected = shops.where((Shop shop) => shop.id == _selectedId).firstOrNull;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _listPane(shops),
        const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
        Expanded(
          child: selected == null ? const EmptyState(icon: Icons.touch_app_outlined, message: 'Pick a shop on the left to see its plan, tablets and sales.', title: 'No shop selected') : _detailPane(selected),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(shopsControllerProvider)
      .when(
        data: _layout,
        error: (Object error, StackTrace stackTrace) => EmptyState(icon: Icons.cloud_off_outlined, message: problemOf(error), title: 'Shops could not be loaded'),
        loading: () => const Center(child: AppLoader()),
      );
}
