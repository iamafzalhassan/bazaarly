import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/tap_card.dart';
import '../../../models/serial_record.dart';

class SerialLookupSheet extends ConsumerStatefulWidget {
  const SerialLookupSheet({super.key, required this.onOpenBill});

  final ValueChanged<String> onOpenBill;

  @override
  ConsumerState<SerialLookupSheet> createState() => _SerialLookupSheetState();
}

class _SerialLookupSheetState extends ConsumerState<SerialLookupSheet> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  final TextEditingController _serialController = TextEditingController();

  bool _isSearching = false;

  List<SerialRecord>? _records;

  Future<void> _search(String _) async {
    final String serial = _serialController.text.trim().toUpperCase();
    if (serial.isEmpty || _isSearching) return;
    setState(() => _isSearching = true);
    List<SerialRecord> records;
    try {
      records = await ref.read(billsControllerProvider.notifier).findSerial(serial);
    } catch (_) {
      records = const <SerialRecord>[];
    }
    if (!mounted) return;
    setState(() {
      _isSearching = false;
      _records = records;
    });
  }

  void _open(SerialRecord record) {
    widget.onOpenBill(record.saleId);
    Navigator.of(context).pop();
  }

  String _warrantyText(SerialRecord record, DateTime now) {
    if (record.isReturned) return 'RETURNED';
    if (!record.hasWarranty) return 'NO WARRANTY';
    final String ends = _dateFormat.format(record.warrantyEndsAt).toUpperCase();
    return record.isInWarrantyAt(now) ? 'IN WARRANTY UNTIL $ends' : 'WARRANTY ENDED $ends';
  }

  Widget _tile(SerialRecord record, DateTime now) => TapCard(
    onTap: () => _open(record),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(record.itemName.isEmpty ? record.serial : '${record.itemName}  ·  ${record.serial}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          <String>[record.saleNumber, 'SOLD ${_dateFormat.format(record.soldAt).toUpperCase()}', if (record.customerName.isNotEmpty) record.customerName].join('  ·  '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.listSecondary,
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(_warrantyText(record, now), maxLines: 1, overflow: TextOverflow.ellipsis, style: record.isInWarrantyAt(now) ? AppTextStyles.listSecondary : AppTextStyles.errorHint),
      ],
    ),
  );

  Widget _results() {
    final List<SerialRecord>? records = _records;
    if (_isSearching) return const Center(child: AppLoader());
    if (records == null) return const EmptyState(icon: Icons.qr_code_scanner, message: 'Type or scan a serial or IMEI to see the bill and the warranty.', title: 'Find a serial');
    if (records.isEmpty) return const EmptyState(icon: Icons.search_off_outlined, message: 'No bill on this tablet has that serial.', title: 'Serial not found');
    final DateTime now = DateTime.now();
    return ListView.separated(
      itemBuilder: (BuildContext context, int index) => _tile(records[index], now),
      itemCount: records.length,
      separatorBuilder: (BuildContext context, int index) => const SizedBox(height: AppSpacing.sm),
    );
  }

  @override
  void dispose() {
    _serialController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: SheetFrame(
      title: 'Find Serial',
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                autofocus: true,
                controller: _serialController,
                inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
                label: 'Serial / IMEI',
                onSubmitted: (String value) => unawaited(_search(value)),
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.search,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: AppSpacing.actionButtonWidth,
              child: FilledButton(onPressed: _isSearching ? null : () => unawaited(_search('')), child: const Text('Find', maxLines: 1)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(height: AppSpacing.pickerListHeight, child: _results()),
      ],
    ),
  );
}
