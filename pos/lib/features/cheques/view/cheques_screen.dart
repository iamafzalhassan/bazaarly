import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../models/cheque.dart';
import '../../../models/cheque_status.dart';
import '../../../models/issued_cheque.dart';
import '../../../models/issued_cheque_status.dart';
import '../providers/issued_cheques_providers.dart';
import '../widgets/cheque_tile.dart';
import '../widgets/issued_cheque_tile.dart';

class ChequesScreen extends ConsumerStatefulWidget {
  const ChequesScreen({super.key});

  @override
  ConsumerState<ChequesScreen> createState() => _ChequesScreenState();
}

class _ChequesScreenState extends ConsumerState<ChequesScreen> {
  final Set<String> _updatingIds = <String>{};

  bool _isIssued = false;

  ChequeStatus _filter = ChequeStatus.holding;

  IssuedChequeStatus _issuedFilter = IssuedChequeStatus.issued;

  void _selectFilter(ChequeStatus status) => setState(() => _filter = status);

  void _selectIssuedFilter(IssuedChequeStatus status) => setState(() => _issuedFilter = status);

  Future<void> _setStatus(Cheque cheque, ChequeStatus status) async {
    if (_updatingIds.contains(cheque.id)) return;
    if (status == ChequeStatus.bounced && !await _confirmBounce(cheque)) return;
    if (!mounted) return;
    setState(() => _updatingIds.add(cheque.id));
    try {
      await ref.read(chequesControllerProvider.notifier).setStatus(cheque, status);
    } catch (_) {
      if (!mounted) return;
      setState(() => _updatingIds.remove(cheque.id));
      context.showErrorSnackBar('The cheque could not be updated. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() => _updatingIds.remove(cheque.id));
    status == ChequeStatus.bounced
        ? context.showErrorSnackBar('Cheque ${cheque.number} marked bounced. ${cheque.amountCents.asLkr} is back on the customer account.')
        : context.showSuccessSnackBar('Cheque ${cheque.number} marked ${status.label.toLowerCase()}');
  }

  Future<bool> _confirmBounce(Cheque cheque) => _confirm(
    cheque.customerId == null ? 'This cheque has no customer account, so the amount cannot be added back to anyone.' : '${cheque.amountCents.asLkr} will be added back to what ${cheque.customerName} owes, and the account will be flagged.',
    'Cheque ${cheque.number} bounced?',
  );

  Future<void> _setIssuedStatus(IssuedCheque cheque, IssuedChequeStatus status) async {
    if (_updatingIds.contains(cheque.id)) return;
    if (status == IssuedChequeStatus.bounced && !await _confirm('${cheque.amountCents.asLkr} will be added back to what you owe ${cheque.supplierName}.', 'Your cheque ${cheque.number} bounced?')) return;
    if (!mounted) return;
    setState(() => _updatingIds.add(cheque.id));
    try {
      await ref.read(issuedChequesControllerProvider.notifier).setStatus(cheque, status);
    } catch (_) {
      if (!mounted) return;
      setState(() => _updatingIds.remove(cheque.id));
      context.showErrorSnackBar('The cheque could not be updated. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() => _updatingIds.remove(cheque.id));
    status == IssuedChequeStatus.bounced
        ? context.showErrorSnackBar('Cheque ${cheque.number} marked bounced. You owe ${cheque.supplierName} ${cheque.amountCents.asLkr} again.')
        : context.showSuccessSnackBar('Cheque ${cheque.number} marked ${status.label.toLowerCase()}');
  }

  Future<bool> _confirm(String message, String title) => ConfirmDialog.show(context, cancelLabel: 'Cancel', confirmLabel: 'Mark Bounced', isDanger: true, message: message, title: title);

  Widget _framed({String? subtitle, required Widget child}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(
        subtitle: subtitle,
        title: 'Cheques',
        trailing: SizedBox(
          width: AppSpacing.listPaneWidth,
          child: SegmentedChoice<bool>(labelOf: (bool isIssued) => isIssued ? 'Issued' : 'Received', onSelected: (bool value) => setState(() => _isIssued = value), options: const <bool>[false, true], selected: _isIssued),
        ),
      ),
      Expanded(child: child),
    ],
  );

  Widget _filterRow(Widget choice) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
    child: Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
        child: choice,
      ),
    ),
  );

  Widget _layout(List<Cheque> cheques) {
    final DateTime now = DateTime.now();
    final Map<ChequeStatus, int> counts = <ChequeStatus, int>{};
    final List<Cheque> visible = <Cheque>[];
    int dueCount = 0;
    int dueCents = 0;
    for (final Cheque cheque in cheques) {
      counts[cheque.status] = (counts[cheque.status] ?? 0) + 1;
      if (cheque.status == _filter) visible.add(cheque);
      if (cheque.isDueBy(now)) {
        dueCount++;
        dueCents += cheque.amountCents;
      }
    }
    return _framed(
      subtitle: dueCount == 0 ? 'NOTHING TO DEPOSIT TODAY' : '$dueCount TO DEPOSIT TODAY  ·  ${dueCents.asLkr}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _filterRow(SegmentedChoice<ChequeStatus>(labelOf: (ChequeStatus status) => '${status.label} (${counts[status] ?? 0})', onSelected: _selectFilter, options: ChequeStatus.values, selected: _filter)),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(icon: Icons.payments_outlined, message: 'Cheques taken at the counter or as payments appear here.', title: 'No ${_filter.label.toLowerCase()} cheques')
                : ListView.separated(
                    itemBuilder: (BuildContext context, int index) =>
                        ChequeTile(cheque: visible[index], isBusy: _updatingIds.contains(visible[index].id), isDue: visible[index].isDueBy(now), onStatus: (ChequeStatus status) => unawaited(_setStatus(visible[index], status))),
                    itemCount: visible.length,
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
                    separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _issuedLayout(List<IssuedCheque> cheques) {
    final DateTime now = DateTime.now();
    final Map<IssuedChequeStatus, int> counts = <IssuedChequeStatus, int>{};
    final List<IssuedCheque> visible = <IssuedCheque>[];
    int dueCount = 0;
    int dueCents = 0;
    for (final IssuedCheque cheque in cheques) {
      counts[cheque.status] = (counts[cheque.status] ?? 0) + 1;
      if (cheque.status == _issuedFilter) visible.add(cheque);
      if (cheque.isDueBy(now)) {
        dueCount++;
        dueCents += cheque.amountCents;
      }
    }
    return _framed(
      subtitle: dueCount == 0 ? 'NOTHING DUE IN THE NEXT ${IssuedCheque.dueWindowDays} DAYS' : '$dueCount DUE IN ${IssuedCheque.dueWindowDays} DAYS  ·  KEEP ${dueCents.asLkr} IN THE BANK',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _filterRow(SegmentedChoice<IssuedChequeStatus>(labelOf: (IssuedChequeStatus status) => '${status.label} (${counts[status] ?? 0})', onSelected: _selectIssuedFilter, options: IssuedChequeStatus.values, selected: _issuedFilter)),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(icon: Icons.outbox_outlined, message: 'Cheques you write to suppliers appear here when you pay by cheque.', title: 'No ${_issuedFilter.label.toLowerCase()} cheques')
                : ListView.separated(
                    itemBuilder: (BuildContext context, int index) => IssuedChequeTile(
                      cheque: visible[index],
                      isBusy: _updatingIds.contains(visible[index].id),
                      isDue: visible[index].isDueBy(now),
                      onStatus: (IssuedChequeStatus status) => unawaited(_setIssuedStatus(visible[index], status)),
                    ),
                    itemCount: visible.length,
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
                    separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _failed() => _framed(
    child: const EmptyState(icon: Icons.error_outline, message: 'Cheques could not be read from this tablet.', title: 'Something went wrong'),
  );

  Widget _loading() => _framed(child: const Center(child: AppLoader()));

  @override
  Widget build(BuildContext context) => _isIssued
      ? ref.watch(issuedChequesControllerProvider).when(data: _issuedLayout, error: (Object error, StackTrace stackTrace) => _failed(), loading: _loading)
      : ref.watch(chequesControllerProvider).when(data: _layout, error: (Object error, StackTrace stackTrace) => _failed(), loading: _loading);
}
