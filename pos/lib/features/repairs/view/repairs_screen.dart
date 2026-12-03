import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/day_closed_exception.dart';
import '../../../models/item.dart';
import '../../../models/repair_job.dart';
import '../../../models/repair_part.dart';
import '../../../models/repair_status.dart';
import '../../../printing/print_outcome.dart';
import '../controller/repair_parts_provider.dart';
import '../widgets/add_part_sheet.dart';
import '../widgets/close_unrepaired_sheet.dart';
import '../widgets/collect_sheet.dart';
import '../widgets/repair_form.dart';
import 'repair_filter.dart';

class RepairsScreen extends ConsumerStatefulWidget {
  const RepairsScreen({super.key});

  @override
  ConsumerState<RepairsScreen> createState() => _RepairsScreenState();
}

class _RepairsScreenState extends ConsumerState<RepairsScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM  h:mm a');
  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');

  final TextEditingController _searchController = TextEditingController();

  bool _isAdvancing = false;
  bool _isCreating = false;

  String? _selectedId;

  RepairFilter _filter = RepairFilter.received;

  void _refresh(String _) => setState(() {});

  Future<bool> _create({required int advanceCents, required String customerName, required String device, required int estimateCents, required String fault, required String phone}) async {
    final RepairJob job;
    try {
      job = await ref.read(repairsControllerProvider.notifier).create(advanceCents: advanceCents, customerName: customerName, device: device, estimateCents: estimateCents, fault: fault, phone: phone);
    } on DayClosedException catch (error) {
      if (mounted) context.showErrorSnackBar(error.message);
      return false;
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The job could not be saved. Try again.');
      return false;
    }
    if (!mounted) return true;
    setState(() {
      _filter = RepairFilter.received;
      _isCreating = false;
      _selectedId = job.id;
    });
    if (job.advanceCents > 0) context.showSuccessSnackBar('${job.number} advance of ${job.advanceCents.asLkr} taken in cash.');
    unawaited(_print(job));
    return true;
  }

  Future<void> _print(RepairJob job) async {
    final PrintOutcome outcome = await ref.read(repairsControllerProvider.notifier).printSlip(job);
    if (!mounted) return;
    outcome.isSent ? context.showSuccessSnackBar('${job.number} slip printed') : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<void> _tellCustomer(RepairJob job) async {
    final bool isOpened = await ref.read(repairsControllerProvider.notifier).tellCustomer(job);
    if (!isOpened && mounted) context.showErrorSnackBar('WhatsApp could not be opened on this tablet.');
  }

  Future<void> _collect(RepairJob job, int partsCents) => showModalBottomSheet<void>(
    builder: (BuildContext context) => CollectSheet(
      job: job,
      onCollect: (int finalCents, int warrantyMonths) => _advance(job, finalCents: finalCents, warrantyMonths: warrantyMonths),
      partsCents: partsCents,
    ),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _closeUnrepaired(RepairJob job) => showModalBottomSheet<void>(
    builder: (BuildContext context) => CloseUnrepairedSheet(job: job, onClose: (RepairStatus status, int keptCents) => _confirmClose(job, status, keptCents)),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _confirmClose(RepairJob job, RepairStatus status, int keptCents) async {
    try {
      await ref.read(repairsControllerProvider.notifier).closeUnrepaired(job, status, keptCents: keptCents);
    } on DayClosedException catch (error) {
      if (mounted) context.showErrorSnackBar(error.message);
      return false;
    } catch (_) {
      if (mounted) context.showErrorSnackBar('${job.number} could not be updated. Try again.');
      return false;
    }
    if (!mounted) return true;
    final int refundCents = job.advanceCents - keptCents;
    context.showSuccessSnackBar(refundCents > 0 ? '${job.number} closed. Give back ${refundCents.asLkr} from the drawer.' : '${job.number} marked ${status.label.toLowerCase()}.');
    return true;
  }

  Future<void> _addPart(RepairJob job) => showModalBottomSheet<void>(
    builder: (BuildContext context) => AddPartSheet(jobNumber: job.number, onAdd: (Item item, int qtyMilli, int unitPriceCents) => _confirmPart(job, item, qtyMilli, unitPriceCents)),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _confirmPart(RepairJob job, Item item, int qtyMilli, int unitPriceCents) async {
    try {
      await ref.read(repairsControllerProvider.notifier).addPart(job, item: item, qtyMilli: qtyMilli, unitPriceCents: unitPriceCents);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The part could not be saved. Try again.');
      return false;
    }
    return true;
  }

  Future<void> _removePart(RepairJob job, RepairPart part) async {
    try {
      await ref.read(repairsControllerProvider.notifier).removePart(job, part);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The part could not be removed. Try again.');
      return;
    }
    if (mounted) context.showSuccessSnackBar('${part.description} put back into stock');
  }

  Future<bool> _advance(RepairJob job, {int? finalCents, int? warrantyMonths}) async {
    if (_isAdvancing) return false;
    setState(() => _isAdvancing = true);
    final RepairStatus? next;
    try {
      next = await ref.read(repairsControllerProvider.notifier).setNextStatus(job, finalCents: finalCents, warrantyMonths: warrantyMonths);
    } catch (_) {
      if (!mounted) return false;
      setState(() => _isAdvancing = false);
      context.showErrorSnackBar('${job.number} could not be updated. Try again.');
      return false;
    }
    if (!mounted) return true;
    setState(() => _isAdvancing = false);
    final int balanceCents = (finalCents ?? job.estimateCents) - job.advanceCents;
    if (next == RepairStatus.collected && balanceCents > 0) context.showSuccessSnackBar('${job.number} balance of ${balanceCents.asLkr} added to the counter bill. Charge it there.');
    return true;
  }

  Widget _tile(RepairJob job) => TapCard(
    onTap: () => setState(() {
      _isCreating = false;
      _selectedId = job.id;
    }),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('${job.number}  ·  ${job.customerName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text(job.status.isClosed ? '${job.status.label.toUpperCase()}  ·  ${job.device}' : job.device, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(job.estimateCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  Widget _listPane(List<RepairJob> jobs) {
    final List<RepairJob> visible = jobs.where((RepairJob job) => _filter.accepts(job.status) && job.matches(_searchController.text)).toList();
    return SizedBox(
      width: AppSpacing.listPaneWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaneHeader(
            subtitle: '${jobs.where((RepairJob job) => job.status == RepairStatus.ready).length} READY TO COLLECT',
            title: 'Repairs',
            trailing: SizedBox(
              width: AppSpacing.actionButtonWidth,
              child: FilledButton.icon(
                icon: const Icon(Icons.add, size: AppSpacing.iconButton),
                label: const Text('New Job', maxLines: 1),
                onPressed: () => setState(() {
                  _isCreating = true;
                  _selectedId = null;
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.sm, AppSpacing.screenPadding, AppSpacing.md),
            child: AppTextField(
              controller: _searchController,
              inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
              label: 'Search Job, Name, Phone or Device',
              onChanged: _refresh,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.md),
            child: SegmentedChoice<RepairFilter>(labelOf: (RepairFilter filter) => filter.label, onSelected: (RepairFilter filter) => setState(() => _filter = filter), options: RepairFilter.values, selected: _filter),
          ),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(
                    icon: _searchController.text.trim().isEmpty ? Icons.build_outlined : Icons.search_off_outlined,
                    message: _searchController.text.trim().isEmpty ? 'Take in a device with New Job and print a slip for the customer.' : 'Nothing matches that search.',
                    title: _searchController.text.trim().isEmpty ? 'No ${_filter.label.toLowerCase()} jobs' : 'No matching jobs',
                  )
                : ListView.separated(
                    itemBuilder: (BuildContext context, int index) => _tile(visible[index]),
                    itemCount: visible.length,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
                    separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _partRow(RepairJob job, RepairPart part) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(part.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('${part.qtyMilli.asQuantity}  ×  ${part.unitPriceCents.asAmount}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.amountColumn,
          child: Text(part.amountCents.asLkr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.amount, textAlign: TextAlign.end),
        ),
        if (!job.status.isClosed)
          IconButton(
            icon: const Icon(Icons.close, size: AppSpacing.iconButton),
            onPressed: () => unawaited(_removePart(job, part)),
            tooltip: 'Put ${part.description} back into stock',
          ),
      ],
    ),
  );

  Widget _parts(RepairJob job, List<RepairPart> parts) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      if (parts.isEmpty) const Text('No parts used yet. Parts come out of shop stock.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      for (int index = 0; index < parts.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _partRow(job, parts[index])],
      if (!job.status.isClosed) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add, size: AppSpacing.iconButton),
            label: const Text('Add Part Used', maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: () => unawaited(_addPart(job)),
          ),
        ),
      ],
    ],
  );

  String _warrantyLine(RepairJob job) {
    final DateTime? until = job.warrantyUntil;
    if (until == null) return job.status == RepairStatus.collected ? 'NO REPAIR WARRANTY' : '';
    return job.isUnderWarranty ? 'UNDER WARRANTY UNTIL ${_dayFormat.format(until).toUpperCase()}' : 'WARRANTY ENDED ${_dayFormat.format(until).toUpperCase()}';
  }

  Widget _detail(RepairJob job) {
    final RepairStatus? next = job.status.next;
    final AsyncValue<List<RepairPart>> partsValue = ref.watch(repairPartsProvider(job.id));
    final List<RepairPart> parts = partsValue.valueOrNull ?? <RepairPart>[];
    final int partsCents = parts.fold(0, (int sum, RepairPart part) => sum + part.amountCents);
    final String warranty = _warrantyLine(job);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: '${job.status.label.toUpperCase()}  ·  ${_dateFormat.format(job.createdAt).toUpperCase()}', title: job.number),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(job.phone.isEmpty ? job.customerName : '${job.customerName}  ·  ${job.phone}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.sectionHeading),
                const SizedBox(height: AppSpacing.sm),
                Text(job.device, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text(job.fault.isEmpty ? 'No fault noted' : job.fault, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                if (warranty.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    warranty,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: job.isUnderWarranty ? AppTextStyles.overline.copyWith(color: AppColors.success) : AppTextStyles.overline,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                StatRow(
                  children: <Widget>[
                    StatTile(label: job.status == RepairStatus.collected ? 'CHARGED' : (job.status.isClosed ? 'KEPT' : 'ESTIMATE'), value: job.estimateCents.asAmount),
                    StatTile(label: 'ADVANCE', value: job.advanceCents.asAmount),
                    StatTile(label: 'PARTS', value: partsCents.asAmount),
                    if (!job.status.isClosed) StatTile(label: 'BALANCE', value: job.balanceCents.asAmount, valueColor: job.balanceCents > 0 ? AppColors.danger : AppColors.success),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.print_outlined, size: AppSpacing.iconButton),
                        label: const Text('Print Slip', maxLines: 1, overflow: TextOverflow.ellipsis),
                        onPressed: () => unawaited(_print(job)),
                      ),
                    ),
                    if (job.phone.isNotEmpty) const SizedBox(width: AppSpacing.md),
                    if (job.phone.isNotEmpty)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => unawaited(_tellCustomer(job)),
                          child: const Text('WhatsApp', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    if (next != null) const SizedBox(width: AppSpacing.md),
                    if (next != null)
                      Expanded(
                        child: FilledButton(
                          onPressed: _isAdvancing || !partsValue.hasValue ? null : () => unawaited(next == RepairStatus.collected ? _collect(job, partsCents) : _advance(job)),
                          child: Text('Mark ${next.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                  ],
                ),
                if (!job.status.isClosed) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _isAdvancing ? null : () => unawaited(_closeUnrepaired(job)),
                      child: const Text('Close Without Repair', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(label: 'PARTS USED'),
                _parts(job, parts),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _rightPane(List<RepairJob> jobs) {
    if (_isCreating) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const PaneHeader(subtitle: 'TAKE IN A DEVICE', title: 'New Repair Job'),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
                  child: RepairForm(onCancel: () => setState(() => _isCreating = false), onCreate: _create),
                ),
              ),
            ),
          ),
        ],
      );
    }
    final RepairJob? selected = jobs.where((RepairJob job) => job.id == _selectedId).firstOrNull;
    if (selected == null) return const EmptyState(icon: Icons.touch_app_outlined, message: 'Pick a job on the left to move it along or reprint the slip.', title: 'No job selected');
    return _detail(selected);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(repairsControllerProvider)
      .when(
        data: (List<RepairJob> jobs) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _listPane(jobs),
            const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
            Expanded(child: _rightPane(jobs)),
          ],
        ),
        error: (Object error, StackTrace stackTrace) => const EmptyState(icon: Icons.error_outline, message: 'Repair jobs could not be read from this tablet.', title: 'Something went wrong'),
        loading: () => const Center(child: AppLoader()),
      );
}
