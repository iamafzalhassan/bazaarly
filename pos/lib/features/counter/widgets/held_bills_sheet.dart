import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/held_bill.dart';
import '../controller/held_bills_controller.dart';

class HeldBillsSheet extends ConsumerWidget {
  const HeldBillsSheet({super.key, required this.onResume});

  static final DateFormat _timeFormat = DateFormat('h:mm a');

  final ValueChanged<HeldBill> onResume;

  Future<void> _confirmDiscard(BuildContext context, WidgetRef ref, HeldBill bill) async {
    final HeldBillsController controller = ref.read(heldBillsControllerProvider.notifier);
    final bool isConfirmed = await ConfirmDialog.show(
      context,
      cancelLabel: 'Keep',
      confirmLabel: 'Discard',
      isDanger: true,
      message: '${bill.lines.length} ${bill.lines.length == 1 ? 'line' : 'lines'} for ${bill.totalCents.asLkr} will be thrown away. Any advance stays on the customer account.',
      title: 'Discard ${bill.label}?',
    );
    if (isConfirmed) await controller.delete(bill.id);
  }

  Widget _tile(BuildContext context, WidgetRef ref, HeldBill bill) => TapCard(
    onTap: () {
      onResume(bill);
      Navigator.of(context).pop();
    },
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(bill.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${bill.lines.length} LINES  ·  HELD AT ${_timeFormat.format(bill.createdAt).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(bill.totalCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline, color: AppColors.danger, size: AppSpacing.iconButton),
          onPressed: () => unawaited(_confirmDiscard(context, ref, bill)),
          tooltip: 'Discard held bill',
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Held Bills',
      children: <Widget>[
        SizedBox(
          height: AppSpacing.pickerListHeight,
          child: ref
              .watch(heldBillsControllerProvider)
              .when(
                data: (List<HeldBill> bills) => bills.isEmpty
                    ? const EmptyState(icon: Icons.pause_circle_outline, message: 'Hold a bill to serve the next customer and come back to it later.', title: 'No held bills')
                    : ListView.separated(
                        itemBuilder: (BuildContext context, int index) => _tile(context, ref, bills[index]),
                        itemCount: bills.length,
                        separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                      ),
                error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Held bills could not be read from this tablet.', title: 'Something went wrong'),
                loading: () => const Center(child: AppLoader()),
              ),
        ),
      ],
    ),
  );
}
