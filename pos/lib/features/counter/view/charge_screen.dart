import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../core/formatters/thousands_formatter.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/customer_account.dart';
import '../../../models/payment_method.dart';
import '../../../models/tender.dart';
import '../../customers/widgets/customer_card.dart';
import '../../customers/widgets/customer_picker_sheet.dart';
import '../widgets/totals_row.dart';

class ChargeScreen extends StatefulWidget {
  const ChargeScreen({
    super.key,
    required this.takesDeliveryNote,
    this.exchangeCents = 0,
    this.exchangeCreditOwedCents = 0,
    required this.subtotalCents,
    required this.billNumber,
    this.account,
    this.onApproveDiscount,
    required this.onCharge,
    required this.onAccountChanged,
  });

  final bool takesDeliveryNote;

  final int exchangeCents;
  final int exchangeCreditOwedCents;
  final int subtotalCents;

  final String billNumber;

  final CustomerAccount? account;

  final Future<bool> Function()? onApproveDiscount;
  final Future<bool> Function(int discountCents, List<Tender> tenders, String note) onCharge;

  final ValueChanged<CustomerAccount?> onAccountChanged;

  @override
  State<ChargeScreen> createState() => _ChargeScreenState();
}

class _ChargeScreenState extends State<ChargeScreen> {
  static const int _maxSuggestions = 4;

  static const List<int> _roundings = <int>[10000, 50000, 100000, 500000];

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  final List<Tender> _tenders = <Tender>[];

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _bankController = TextEditingController();
  final TextEditingController _chequeNumberController = TextEditingController();
  final TextEditingController _discountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();

  bool _isCharging = false;

  DateTime _chequeDate = DateTime.now();

  PaymentMethod _method = PaymentMethod.cash;

  late CustomerAccount? _account = widget.account;

  bool get _canComplete => !_isCharging && _entryProblem == null && _tendersProblem == null && !_hasDiscountError && _totalCents > 0 && _paidCents + _entryCents >= _totalCents;
  bool get _hasDiscountError => _discountCents > widget.subtotalCents;

  int get _changeCents => max(0, _paidCents + _entryCents - _totalCents - _exchangeToAccountCents);
  int get _creditPaidCents => _tenders.where((Tender tender) => tender.method == PaymentMethod.credit).fold(0, (int sum, Tender tender) => sum + tender.amountCents);
  int get _discountCents => _discountController.text.asCentsOrNull ?? 0;
  int get _dueCents => max(0, _totalCents - _paidCents);
  int get _entryCents => _amountController.text.asCentsOrNull ?? 0;
  int get _exchangeToAccountCents => min(max(0, widget.exchangeCents - _totalCents), widget.exchangeCreditOwedCents);
  int get _nonCashPaidCents => _tenders.where((Tender tender) => !tender.method.isCash).fold(0, (int sum, Tender tender) => sum + tender.amountCents);
  int get _paidCents => _tenders.fold(widget.exchangeCents, (int sum, Tender tender) => sum + tender.amountCents);
  int get _totalCents => max(0, widget.subtotalCents - _discountCents);

  String? get _entryProblem {
    final CustomerAccount? account = _account;
    if (_entryCents <= 0) return null;
    if (_method.needsCustomer && account == null) return 'Choose a customer to take a ${_method.label.toLowerCase()} payment';
    if (!_method.isCash && _entryCents > _dueCents) return 'Only cash can be more than the ${_dueCents.asLkr} due';
    if (_method == PaymentMethod.credit && account != null && !account.canTakeCredit(_creditPaidCents + _entryCents)) return 'This puts ${account.customer.name} over the ${account.customer.creditLimitCents.asLkr} credit limit';
    if (_method == PaymentMethod.cheque && (_chequeNumberController.text.trim().isEmpty || _bankController.text.trim().isEmpty)) return 'Enter the cheque number and the bank';
    return null;
  }

  String? get _tendersProblem {
    final CustomerAccount? account = _account;
    if (account == null && _tenders.any((Tender tender) => tender.method.needsCustomer)) return 'Choose a customer for the cheque or credit payment';
    if (account != null && _creditPaidCents > 0 && !account.canTakeCredit(_creditPaidCents)) return 'This puts ${account.customer.name} over the ${account.customer.creditLimitCents.asLkr} credit limit';
    if (_nonCashPaidCents > _totalCents) return 'The payments are more than the total. Remove one.';
    return null;
  }

  List<int> get _suggestions {
    final int due = _dueCents;
    final Set<int> amounts = <int>{due, for (final int step in _roundings) (due + step - 1) ~/ step * step};
    return (amounts.where((int amount) => amount > 0).toList()..sort()).take(_maxSuggestions).toList();
  }

  Tender? get _pendingTender => _entryCents <= 0 || _entryProblem != null
      ? null
      : Tender(
          amountCents: _entryCents,
          bank: _bankController.text.trim().toUpperCase(),
          chequeNumber: _chequeNumberController.text.trim().toUpperCase(),
          reference: _referenceController.text.trim().toUpperCase(),
          chequeDate: _method == PaymentMethod.cheque ? _chequeDate : null,
          method: _method,
        );

  void _refresh(String _) => setState(() {});

  void _refreshDue(String _) => setState(() => _amountController.text = _dueCents > 0 ? _dueCents.asAmount : '');

  void _selectMethod(PaymentMethod method) => setState(() {
    _method = method;
    _amountController.text = _dueCents > 0 ? _dueCents.asAmount : '';
  });

  void _setAmount(int cents) => setState(() => _amountController.text = cents.asAmount);

  void _addPayment() {
    final Tender? tender = _pendingTender;
    if (tender == null || !tender.method.isCash && tender.amountCents > _dueCents) return;
    setState(() {
      _tenders.add(tender);
      _bankController.clear();
      _chequeNumberController.clear();
      _referenceController.clear();
      _amountController.text = _dueCents > 0 ? _dueCents.asAmount : '';
    });
  }

  void _removeTender(int index) => setState(() {
    _tenders.removeAt(index);
    _amountController.text = _dueCents > 0 ? _dueCents.asAmount : '';
  });

  Future<void> _pickCustomer() => showModalBottomSheet<void>(
    builder: (BuildContext context) => CustomerPickerSheet(onSelected: _setAccount, selectedId: _account?.customer.id),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  void _setAccount(CustomerAccount? account) {
    setState(() => _account = account);
    widget.onAccountChanged(account);
  }

  Future<void> _pickChequeDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(context: context, firstDate: DateTime(now.year - 1), initialDate: _chequeDate, lastDate: DateTime(now.year + 1, 12, 31));
    if (picked != null && mounted) setState(() => _chequeDate = picked);
  }

  Future<void> _complete() async {
    if (!_canComplete) return;
    final Tender? pending = _pendingTender;
    setState(() => _isCharging = true);
    final Future<bool> Function()? approve = widget.onApproveDiscount;
    final bool isApproved = _discountCents == 0 || approve == null || await approve();
    if (!mounted) return;
    if (!isApproved) {
      setState(() => _isCharging = false);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final bool isDone = await widget.onCharge(_discountCents, <Tender>[..._tenders, ?pending], _noteController.text.trim().toUpperCase());
    if (!mounted) return;
    if (isDone) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isCharging = false);
  }

  Widget _moneyField({required TextEditingController controller, bool autofocus = false, required String label, required ValueChanged<String> onChanged}) => AppTextField(
    autofocus: autofocus,
    controller: controller,
    inputFormatters: const <TextInputFormatter>[ThousandsFormatter()],
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    label: label,
    onChanged: onChanged,
    prefixText: 'Rs. ',
    selectAllOnFocus: true,
    textInputAction: TextInputAction.done,
  );

  Widget _textField(TextEditingController controller, String label) =>
      AppTextField(controller: controller, inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()], label: label, onChanged: _refresh, textCapitalization: TextCapitalization.characters, textInputAction: TextInputAction.next);

  Widget _exchangeRow(String label, int cents) => SizedBox(
    height: AppSpacing.touchTarget,
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.label),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(cents.asLkr, maxLines: 1, style: AppTextStyles.totalsValue),
      ],
    ),
  );

  Widget _tenderRow(int index) {
    final Tender tender = _tenders[index];
    return SizedBox(
      height: AppSpacing.touchTarget,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(tender.detail.isEmpty ? tender.method.label : '${tender.method.label}  ·  ${tender.detail}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.label),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(tender.amountCents.asLkr, maxLines: 1, style: AppTextStyles.totalsValue),
          IconButton(
            icon: const Icon(Icons.close, size: AppSpacing.iconButton),
            onPressed: _isCharging ? null : () => _removeTender(index),
            tooltip: 'Remove payment',
          ),
        ],
      ),
    );
  }

  Widget _summaryPane() {
    final String? tendersProblem = _tendersProblem;
    return Container(
      color: AppColors.surfaceSunken,
      width: AppSpacing.cartPaneWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaneHeader(subtitle: 'BILL ${widget.billNumber}', title: 'Charge'),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  CustomerCard(account: _account, onTap: _isCharging ? null : () => unawaited(_pickCustomer())),
                  const SizedBox(height: AppSpacing.lg),
                  TotalsRow(cents: widget.subtotalCents, label: 'Subtotal'),
                  const SizedBox(height: AppSpacing.md),
                  _moneyField(controller: _discountController, label: 'Discount (Optional)', onChanged: _refreshDue),
                  if (_hasDiscountError) const SizedBox(height: AppSpacing.sm),
                  if (_hasDiscountError) const Text('The discount cannot be more than the bill', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                  if (widget.takesDeliveryNote) const SizedBox(height: AppSpacing.md),
                  if (widget.takesDeliveryNote) _textField(_noteController, 'Delivery: Transport, Lorry, Packages'),
                  const SizedBox(height: AppSpacing.md),
                  const DottedDivider(),
                  const SizedBox(height: AppSpacing.md),
                  TotalsRow(cents: _totalCents, isBold: true, label: 'Total'),
                  if (_tenders.isNotEmpty || widget.exchangeCents > 0) const SizedBox(height: AppSpacing.md),
                  if (widget.exchangeCents > 0) _exchangeRow('Exchange Credit', widget.exchangeCents),
                  if (_exchangeToAccountCents > 0) _exchangeRow('Back to Account', -_exchangeToAccountCents),
                  for (int index = 0; index < _tenders.length; index++) _tenderRow(index),
                  if (tendersProblem != null) const SizedBox(height: AppSpacing.sm),
                  if (tendersProblem != null) Text(tendersProblem, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const DottedDivider(),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(_changeCents > 0 ? 'Change to Give' : 'Still Due', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.sectionHeading),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text((_changeCents > 0 ? _changeCents : max(0, _dueCents - _entryCents)).asLkr, maxLines: 1, style: AppTextStyles.totalsValueBold.copyWith(color: _changeCents > 0 ? AppColors.success : AppColors.textPrimary)),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                SheetActions(
                  primary: FilledButton(
                    onPressed: _canComplete ? () => unawaited(_complete()) : null,
                    child: _isCharging ? const AppLoader(color: AppColors.textSecondary) : const Text('Complete Sale', maxLines: 1),
                  ),
                  secondary: OutlinedButton(onPressed: _isCharging ? null : () => Navigator.of(context).pop(), child: const Text('Back to Bill', maxLines: 1)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _suggestionRow() {
    final List<int> suggestions = _suggestions;
    return Row(
      children: <Widget>[
        for (int index = 0; index < suggestions.length; index++) ...<Widget>[
          if (index > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: OutlinedButton(
              onPressed: () => _setAmount(suggestions[index]),
              child: Text(index == 0 ? 'Exact' : suggestions[index].asAmount, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ],
    );
  }

  Widget _methodFields() => switch (_method) {
    PaymentMethod.cash => _suggestionRow(),
    PaymentMethod.cheque => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: _textField(_chequeNumberController, 'Cheque Number')),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: _textField(_bankController, 'Bank and Branch')),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          icon: const Icon(Icons.event_outlined, size: AppSpacing.iconButton),
          label: Text('Cheque Date  ${_dateFormat.format(_chequeDate).toUpperCase()}', maxLines: 1),
          onPressed: () => unawaited(_pickChequeDate()),
        ),
      ],
    ),
    PaymentMethod.credit => Text(
      _account == null ? 'Choose a customer on the right to sell on credit.' : 'The amount is added to what ${_account!.customer.name} owes.',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.listSecondary,
    ),
    _ => _textField(_referenceController, 'Reference (Optional)'),
  };

  Widget _entryPane() {
    final String? problem = _entryProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: 'DUE ${_dueCents.asLkr}', title: 'Payment'),
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.lg),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SectionHeader(label: 'PAID BY'),
                    SegmentedChoice<PaymentMethod>(labelOf: (PaymentMethod method) => method.label, onSelected: _selectMethod, options: PaymentMethod.values, selected: _method),
                    const SizedBox(height: AppSpacing.lg),
                    _moneyField(autofocus: true, controller: _amountController, label: _method.isCash ? 'Cash Received' : '${_method.label} Amount', onChanged: _refresh),
                    const SizedBox(height: AppSpacing.md),
                    _methodFields(),
                    if (problem != null) const SizedBox(height: AppSpacing.sm),
                    if (problem != null) Text(problem, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                    const SizedBox(height: AppSpacing.lg),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.call_split, size: AppSpacing.iconButton),
                        label: const Text('Add and Split the Rest', maxLines: 1),
                        onPressed: _pendingTender != null && _entryCents < _dueCents ? _addPayment : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _amountController.text = _dueCents > 0 ? _dueCents.asAmount : '';
  }

  @override
  void didUpdateWidget(ChargeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subtotalCents != widget.subtotalCents && !_isCharging) _amountController.text = _dueCents > 0 ? _dueCents.asAmount : '';
  }

  @override
  void dispose() {
    _amountController.dispose();
    _bankController.dispose();
    _chequeNumberController.dispose();
    _discountController.dispose();
    _noteController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isCharging,
    child: Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(child: _entryPane()),
            const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
            _summaryPane(),
          ],
        ),
      ),
    ),
  );
}
