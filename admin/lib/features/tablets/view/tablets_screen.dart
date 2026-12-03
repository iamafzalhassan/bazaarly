import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/app_theme.dart';
import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../models/shop.dart';
import '../../../models/tablet.dart';
import 'tablet_filter.dart';

class TabletsScreen extends ConsumerStatefulWidget {
  const TabletsScreen({super.key, required this.onOpenShop});

  final ValueChanged<String> onOpenShop;

  @override
  ConsumerState<TabletsScreen> createState() => _TabletsScreenState();
}

class _TabletsScreenState extends ConsumerState<TabletsScreen> {
  static final DateFormat _timeFormat = DateFormat('dd MMM yy h:mm a');

  TabletFilter _filter = TabletFilter.all;

  Future<void> _toggle(Tablet tablet, String shopName) async {
    if (!tablet.isAdminLocked) {
      final bool isConfirmed = await ConfirmDialog.show(
        context,
        cancelLabel: 'Cancel',
        confirmLabel: 'Lock Tablet',
        isDanger: true,
        message: '${tablet.name} of $shopName stops working the next time it goes online and can no longer send data. The shop owner cannot unlock it.',
        title: 'Lock ${tablet.name}?',
      );
      if (!isConfirmed || !mounted) return;
    }
    final String? problem = await ref.read(tabletsControllerProvider.notifier).setLocked(tablet, isLocked: !tablet.isAdminLocked);
    if (!mounted) return;
    problem == null ? context.showSuccessSnackBar(tablet.isAdminLocked ? '${tablet.name} unlocked' : '${tablet.name} locked') : context.showErrorSnackBar(problem);
  }

  Widget _row(Tablet tablet, String shopName) => Padding(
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
                '$shopName  ·  LAST SEEN ${_timeFormat.format(tablet.lastSeen).toUpperCase()}${tablet.isLocked ? '  ·  ${tablet.lockLabel}' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tablet.isLocked || tablet.isSilent ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: () => widget.onOpenShop(tablet.shopId),
            child: const Text('Open Shop', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: () => unawaited(_toggle(tablet, shopName)),
            style: tablet.isAdminLocked ? null : AppTheme.dangerButton,
            child: Text(tablet.isAdminLocked ? 'Unlock' : 'Lock Tablet', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    ),
  );

  Widget _list(List<Tablet> tablets, Map<String, Shop> shopsById) {
    final List<Tablet> visible = tablets.where(_filter.accepts).toList();
    if (visible.isEmpty) {
      return EmptyState(
        icon: Icons.tablet_android_outlined,
        message: tablets.isEmpty ? 'Tablets appear here after they sync for the first time.' : 'No tablet matches this filter.',
        title: tablets.isEmpty ? 'No tablets yet' : 'Nothing here',
      );
    }
    return ListView.separated(
      itemBuilder: (BuildContext context, int index) => _row(visible[index], shopsById[visible[index].shopId]?.displayName ?? 'UNKNOWN SHOP'),
      itemCount: visible.length,
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
      separatorBuilder: (BuildContext context, int index) => const DottedDivider(color: AppColors.divider),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Tablet>> tablets = ref.watch(tabletsControllerProvider);
    final Map<String, Shop> shopsById = <String, Shop>{for (final Shop shop in ref.watch(shopsControllerProvider).valueOrNull ?? <Shop>[]) shop.id: shop};
    final List<Tablet> all = tablets.valueOrNull ?? <Tablet>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: '${all.length} TABLETS  ·  ${all.where((Tablet tablet) => tablet.isLocked).length} LOCKED', title: 'Tablets'),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
              child: SegmentedChoice<TabletFilter>(labelOf: (TabletFilter filter) => filter.label, onSelected: (TabletFilter filter) => setState(() => _filter = filter), options: TabletFilter.values, selected: _filter),
            ),
          ),
        ),
        Expanded(
          child: tablets.when(
            data: (List<Tablet> rows) => _list(rows, shopsById),
            error: (Object error, StackTrace stackTrace) => EmptyState(icon: Icons.cloud_off_outlined, message: problemOf(error), title: 'Tablets could not be loaded'),
            loading: () => const Center(child: AppLoader()),
          ),
        ),
      ],
    );
  }
}
