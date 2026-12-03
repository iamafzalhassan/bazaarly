import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/overdue_account.dart';

class OverdueRemindersSheet extends StatefulWidget {
  const OverdueRemindersSheet({super.key, required this.onSend, required this.loadOverdue});

  final Future<bool> Function(OverdueAccount overdue) onSend;

  final Future<List<OverdueAccount>> Function() loadOverdue;

  @override
  State<OverdueRemindersSheet> createState() => _OverdueRemindersSheetState();
}

class _OverdueRemindersSheetState extends State<OverdueRemindersSheet> {
  final Set<String> _sentIds = <String>{};

  late final Future<List<OverdueAccount>> _overdue = widget.loadOverdue();

  bool _isSending = false;

  Future<void> _send(OverdueAccount overdue) async {
    if (_isSending) return;
    setState(() => _isSending = true);
    final bool isOpened = await widget.onSend(overdue);
    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (isOpened) _sentIds.add(overdue.account.customer.id);
    });
  }

  Widget _row(OverdueAccount overdue) {
    final bool isSent = _sentIds.contains(overdue.account.customer.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(overdue.account.customer.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  overdue.hasPhone ? '${overdue.account.customer.phone}  ·  OLDEST ${overdue.oldestDays} DAYS' : 'NO PHONE NUMBER  ·  OLDEST ${overdue.oldestDays} DAYS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: overdue.hasPhone ? AppTextStyles.listSecondary : AppTextStyles.errorHint,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: AppSpacing.amountColumn,
            child: Text(
              overdue.overdueCents.asAmount,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.amount.copyWith(color: AppColors.danger),
              textAlign: TextAlign.end,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: AppSpacing.actionButtonWidth,
            child: isSent
                ? OutlinedButton.icon(
                    icon: const Icon(Icons.check, size: AppSpacing.iconButton),
                    label: const Text('Sent', maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: _isSending ? null : () => unawaited(_send(overdue)),
                  )
                : FilledButton(
                    onPressed: overdue.hasPhone && !_isSending ? () => unawaited(_send(overdue)) : null,
                    child: const Text('Send', maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<OverdueAccount> accounts) {
    if (accounts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text('Nobody has a balance older than 30 days.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      );
    }
    final OverdueAccount? next = accounts.where((OverdueAccount overdue) => overdue.hasPhone && !_sentIds.contains(overdue.account.customer.id)).firstOrNull;
    final int totalCents = accounts.fold(0, (int sum, OverdueAccount overdue) => sum + overdue.overdueCents);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('${accounts.length} CUSTOMERS  ·  ${totalCents.asLkr} OVERDUE  ·  ${_sentIds.length} SENT', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        const SizedBox(height: AppSpacing.sm),
        const Text('WhatsApp opens one chat at a time. Tap Send Next, press send in WhatsApp, then come back for the next one.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: AppSpacing.pickerListHeight),
          child: ListView.separated(
            itemBuilder: (BuildContext context, int index) => _row(accounts[index]),
            itemCount: accounts.length,
            separatorBuilder: (BuildContext context, int index) => const DottedDivider(color: AppColors.divider),
            shrinkWrap: true,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SheetActions(
          primary: FilledButton(
            onPressed: next == null || _isSending ? null : () => unawaited(_send(next)),
            child: Text(next == null ? 'All Sent' : 'Send Next  ·  ${next.account.customer.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          secondary: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Overdue Reminders',
      children: <Widget>[
        FutureBuilder<List<OverdueAccount>>(
          builder: (BuildContext context, AsyncSnapshot<List<OverdueAccount>> snapshot) {
            if (snapshot.hasError) return const Text('Overdue accounts could not be read.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint);
            final List<OverdueAccount>? accounts = snapshot.data;
            return accounts == null ? const Center(child: AppLoader()) : _list(accounts);
          },
          future: _overdue,
        ),
      ],
    ),
  );
}
