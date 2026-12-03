import 'dart:convert';
import 'dart:typed_data';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:intl/intl.dart';

import '../core/extensions/number_formatting.dart';
import '../models/cart_line.dart';
import '../models/customer_account.dart';
import '../models/day_close.dart';
import '../models/day_summary.dart';
import '../models/ledger_entry.dart';
import '../models/payment_method.dart';
import '../models/price_tier.dart';
import '../models/repair_job.dart';
import '../models/repair_status.dart';
import '../models/sale.dart';
import '../models/shop_profile.dart';
import '../models/tax_mode.dart';
import '../models/tender.dart';
import '../models/thermal_paper.dart';

abstract final class ThermalBillBuilder {
  static const int _charDots = 12;
  static const int _chars58 = 32;
  static const int _chars80 = 48;
  static const int _columnGapDots = 5;
  static const int _firstColumnGapDots = 6;
  static const int _itemAmountWidth = 5;
  static const int _itemLabelWidth = 7;
  static const int _metaLabelWidth = 4;
  static const int _metaValueWidth = 8;
  static const int _statementEntries = 20;
  static const int _totalAmountWidth = 6;
  static const int _totalLabelWidth = 6;

  static const String _billHeading = 'BILL';
  static const String _creditNoteHeading = 'CREDIT NOTE';
  static const String _dayCloseHeading = 'Z-REPORT';
  static const String _exemptNote = '* VAT EXEMPT';
  static const String _jobHeading = 'REPAIR JOB';
  static const String _jobNote = 'BRING THIS SLIP TO COLLECT';
  static const String _quoteHeading = 'QUOTATION';
  static const String _quoteNote = 'PRICES VALID FOR TODAY ONLY';
  static const String _receiptHeading = 'PAYMENT RECEIPT';
  static const String _returnHeading = 'RETURN';
  static const String _statementHeading = 'ACCOUNT STATEMENT';
  static const String _taxInvoiceHeading = 'TAX INVOICE';
  static const String _testHeading = 'TEST PRINT';
  static const String _testMessage = 'THE PRINTER IS READY FOR BILLS';
  static const String _thanks = 'THANK YOU, COME AGAIN';

  static const PosStyles _centered = PosStyles(align: PosAlign.center);
  static const PosStyles _centeredBold = PosStyles(align: PosAlign.center, bold: true);
  static const PosStyles _label = PosStyles(align: PosAlign.left, bold: true);
  static const PosStyles _value = PosStyles(align: PosAlign.right);
  static const PosStyles _valueBold = PosStyles(align: PosAlign.right, bold: true);

  static final DateFormat _dateFormat = DateFormat('dd MMM yy h:mm a');
  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _shortDate = DateFormat('dd MMM');

  static Future<CapabilityProfile>? _capabilities;

  static Future<List<int>> build({bool isQuote = false, int? balanceCents, DateTime? validUntil, required ShopProfile profile, required Sale sale, required ThermalPaper paper}) async {
    final bool showsVat = profile.taxMode.printsTaxInvoice;
    final Generator generator = await _generator(paper);
    return <int>[
      ...generator.reset(),
      ..._header(generator, profile, paper, isQuote ? _quoteHeading : _saleHeading(sale, profile)),
      ..._meta(generator, sale, paper),
      ..._lines(generator, sale.lines, paper, showsVat: showsVat),
      ..._totals(generator, sale, showsVat: showsVat),
      if (balanceCents != null) ..._amount(generator, 'ACCOUNT NOW', balanceCents.asAmount, isBold: true),
      if (balanceCents != null) ...generator.hr(),
      if (isQuote) ...generator.text(validUntil == null ? _quoteNote : 'VALID UNTIL ${_dayFormat.format(validUntil).toUpperCase()}', styles: _centered),
      ..._footer(generator),
    ];
  }

  static Future<List<int>> buildStatement({required ShopProfile profile, required CustomerAccount account, required List<LedgerEntry> entries, required ThermalPaper paper}) async {
    final Generator generator = await _generator(paper);
    final List<LedgerEntry> recent = entries.take(_statementEntries).toList().reversed.toList();
    final int broughtForwardCents = account.balanceCents - recent.fold(0, (int sum, LedgerEntry entry) => sum + entry.amountCents);
    final int labelChars = _columnChars(paper, start: 0, width: _totalLabelWidth);
    return <int>[
      ...generator.reset(),
      ..._header(generator, profile, paper, _statementHeading),
      ...generator.hr(),
      ..._pair(generator, 'NAME', account.customer.name, paper),
      if (account.customer.phone.isNotEmpty) ..._pair(generator, 'PHONE', account.customer.phone, paper),
      ..._pair(generator, 'DATE', _dateFormat.format(DateTime.now()).toUpperCase(), paper),
      ...generator.hr(),
      if (entries.length > recent.length || broughtForwardCents != 0) ..._amount(generator, 'BROUGHT FORWARD', broughtForwardCents.asAmount, isBold: false),
      for (final LedgerEntry entry in recent) ...<int>[
        for (final (int index, String line) in _wrap('${_shortDate.format(entry.createdAt).toUpperCase()} ${entry.kind.label.toUpperCase()}', labelChars).indexed)
          ..._amount(generator, line, index == 0 ? entry.amountCents.asAmount : '', isBold: false),
        if (entry.note.isNotEmpty)
          for (final String line in _wrapIndented('  ', entry.note, labelChars)) ...generator.text(line),
      ],
      ...generator.hr(),
      ..._amount(generator, account.balanceCents < 0 ? 'ADVANCE' : 'BALANCE', account.balanceCents.abs().asAmount, isBold: true),
      ...generator.hr(),
      ..._footer(generator),
    ];
  }

  static Future<List<int>> buildPaymentReceipt({required CustomerAccount account, required DateTime receivedAt, required ShopProfile profile, required Tender tender, required ThermalPaper paper}) async {
    final Generator generator = await _generator(paper);
    final DateTime? chequeDate = tender.chequeDate;
    return <int>[
      ...generator.reset(),
      ..._header(generator, profile, paper, _receiptHeading),
      ...generator.hr(),
      ..._pair(generator, 'DATE', _dateFormat.format(receivedAt).toUpperCase(), paper),
      ..._pair(generator, 'FROM', account.customer.name, paper),
      if (account.customer.phone.isNotEmpty) ..._pair(generator, 'PHONE', account.customer.phone, paper),
      if (tender.method == PaymentMethod.cheque) ..._pair(generator, 'CHEQUE', tender.detail, paper),
      if (tender.method == PaymentMethod.cheque && chequeDate != null) ..._pair(generator, 'DATED', _dayFormat.format(chequeDate).toUpperCase(), paper),
      if (tender.method != PaymentMethod.cheque && tender.reference.isNotEmpty) ..._pair(generator, 'REF', tender.reference, paper),
      ...generator.hr(),
      ..._amount(generator, 'PAID ${tender.method.label.toUpperCase()}', tender.amountCents.asAmount, isBold: true),
      ..._amount(generator, account.balanceCents < 0 ? 'ADVANCE NOW' : 'BALANCE NOW', account.balanceCents.abs().asAmount, isBold: false),
      ...generator.hr(),
      ..._footer(generator),
    ];
  }

  static Future<List<int>> buildJobSlip({required RepairJob job, required ShopProfile profile, required ThermalPaper paper}) async {
    final Generator generator = await _generator(paper);
    return <int>[
      ...generator.reset(),
      ..._header(generator, profile, paper, _jobHeading),
      ...generator.hr(),
      ..._pair(generator, 'JOB', job.number, paper),
      ..._pair(generator, 'DATE', _dateFormat.format(job.createdAt).toUpperCase(), paper),
      ..._pair(generator, 'NAME', job.customerName, paper),
      if (job.phone.isNotEmpty) ..._pair(generator, 'PHONE', job.phone, paper),
      ...generator.hr(),
      for (final String line in _wrap(job.device, _lineChars(paper))) ...generator.text(line, styles: _label),
      if (job.fault.isNotEmpty)
        for (final String line in _wrap(job.fault, _lineChars(paper))) ...generator.text(line),
      ...generator.hr(),
      ..._amount(generator, job.status == RepairStatus.collected ? 'CHARGE' : (job.status.isClosed ? 'KEPT' : 'ESTIMATE'), job.estimateCents.asAmount, isBold: false),
      if (job.advanceCents > 0) ..._amount(generator, 'ADVANCE', job.advanceCents.asAmount, isBold: false),
      if (job.refundedCents > 0) ..._amount(generator, 'REFUNDED', job.refundedCents.asAmount, isBold: true),
      if (!job.status.isClosed || job.status == RepairStatus.collected) ..._amount(generator, 'BALANCE', job.balanceCents.asAmount, isBold: true),
      if (job.warrantyUntil != null) ..._pair(generator, 'WARRANTY', 'UNTIL ${_dayFormat.format(job.warrantyUntil!).toUpperCase()}', paper),
      ...generator.hr(),
      ...generator.text(_jobNote, styles: _centered),
      ...generator.feed(2),
      ...generator.cut(),
    ];
  }

  static Future<List<int>> buildDayClose({required DayClose close, required ShopProfile profile, required ThermalPaper paper}) async {
    final Generator generator = await _generator(paper);
    final DaySummary summary = close.summary;
    return <int>[
      ...generator.reset(),
      ..._header(generator, profile, paper, _dayCloseHeading),
      ...generator.hr(),
      ..._pair(generator, 'Z NO', close.number, paper),
      ..._pair(generator, 'DAY', _dayFormat.format(close.day).toUpperCase(), paper),
      ..._pair(generator, 'CLOSED', _dateFormat.format(close.createdAt).toUpperCase(), paper),
      if (close.staffName.isNotEmpty) ..._pair(generator, 'BY', close.staffName, paper),
      ...generator.hr(),
      ..._amount(generator, 'SOLD', summary.salesCents.asAmount, isBold: false),
      ..._amount(generator, 'RETURNS', summary.returnsCents.asAmount, isBold: false),
      ..._amount(generator, 'NET SALES', summary.netSalesCents.asAmount, isBold: true),
      ..._amount(generator, 'BILLS', '${summary.billCount}', isBold: false),
      ...generator.hr(),
      for (final PaymentMethod method in PaymentMethod.values)
        if (summary.byMethod.containsKey(method)) ..._amount(generator, method == PaymentMethod.credit ? 'ON CREDIT' : method.label.toUpperCase(), (summary.byMethod[method] ?? 0).asAmount, isBold: false),
      ...generator.hr(),
      if (summary.floatCents > 0) ..._amount(generator, 'FLOAT', summary.floatCents.asAmount, isBold: false),
      if (summary.cashInCents > 0) ..._amount(generator, 'CASH IN', summary.cashInCents.asAmount, isBold: false),
      if (summary.cashOutCents > 0) ..._amount(generator, 'CASH OUT', (-summary.cashOutCents).asAmount, isBold: false),
      if (summary.supplierCashCents > 0) ..._amount(generator, 'SUPPLIERS', (-summary.supplierCashCents).asAmount, isBold: false),
      ..._amount(generator, 'EXPENSES', (-summary.expensesCents).asAmount, isBold: false),
      ..._amount(generator, 'EXPECTED CASH', summary.expectedCashCents.asAmount, isBold: true),
      if (summary.cashUpAt != null && summary.cashUpExpectedCents != summary.expectedCashCents) ..._amount(generator, 'EXPECTED AT COUNT', summary.cashUpExpectedCents.asAmount, isBold: false),
      if (summary.cashUpAt != null) ..._amount(generator, 'COUNTED', summary.cashCountedCents.asAmount, isBold: false),
      if (summary.cashUpAt != null) ..._amount(generator, summary.cashUpDifferenceCents < 0 ? 'SHORT' : 'OVER', summary.cashUpDifferenceCents.abs().asAmount, isBold: true),
      ...generator.hr(),
      ...generator.feed(2),
      ...generator.cut(),
    ];
  }

  static Future<List<int>> buildTest({required ShopProfile profile, required ThermalPaper paper}) async {
    final Generator generator = await _generator(paper);
    return <int>[
      ...generator.reset(),
      ..._header(generator, profile, paper, _testHeading),
      ...generator.hr(),
      ...generator.text(_testMessage, styles: _centered),
      ...generator.text(paper.label.toUpperCase(), styles: _centered),
      ...generator.feed(2),
      ...generator.cut(),
    ];
  }

  static Future<Generator> _generator(ThermalPaper paper) async => Generator(_paperSize(paper), await (_capabilities ??= _loadCapabilities()), codec: const _ThermalCodec());

  static Future<CapabilityProfile> _loadCapabilities() async {
    try {
      return await CapabilityProfile.load();
    } catch (_) {
      _capabilities = null;
      rethrow;
    }
  }

  static List<int> _header(Generator generator, ShopProfile profile, ThermalPaper paper, String heading) {
    final int lineChars = _lineChars(paper);
    return <int>[
      for (final String line in _wrap(profile.name, paper == ThermalPaper.mm58 ? lineChars : lineChars ~/ 2)) ...generator.text(line, styles: _shopNameStyle(paper)),
      for (final String detail in <String>[
        profile.addressLine,
        profile.printablePhones.join('  |  '),
        if (profile.taxMode.printsTaxInvoice && profile.vatNumber.isNotEmpty) 'VAT NO ${profile.vatNumber}',
        if (profile.tin.isNotEmpty) 'TIN ${profile.tin}',
      ])
        if (detail.isNotEmpty)
          for (final String line in _wrap(detail, lineChars)) ...generator.text(line, styles: _centered),
      ...generator.hr(),
      ...generator.text(heading, styles: _centeredBold),
    ];
  }

  static List<int> _meta(Generator generator, Sale sale, ThermalPaper paper) => <int>[
    ...generator.hr(),
    ..._pair(generator, 'NO', sale.number, paper),
    ..._pair(generator, 'DATE', _dateFormat.format(sale.createdAt).toUpperCase(), paper),
    if (sale.customerName.isNotEmpty) ..._pair(generator, 'BILL TO', sale.customerName, paper),
    if ((sale.customer?.address ?? '').isNotEmpty) ..._pair(generator, 'ADDRESS', sale.customer!.address, paper),
    if (sale.note.isNotEmpty) ..._pair(generator, 'DELIVERY', sale.note, paper),
    if (sale.tier == PriceTier.wholesale) ..._pair(generator, 'PRICE', sale.tier.label.toUpperCase(), paper),
  ];

  static List<int> _lines(Generator generator, List<CartLine> lines, ThermalPaper paper, {required bool showsVat}) => <int>[
    ...generator.hr(),
    for (final (int index, CartLine line) in lines.indexed) ...<int>[if (index > 0) ...generator.emptyLines(1), ..._line(generator, '${index + 1}. ', line, paper, isExemptMarked: showsVat && line.isVatExempt)],
  ];

  static List<int> _line(Generator generator, String prefix, CartLine line, ThermalPaper paper, {required bool isExemptMarked}) {
    final List<String> qtyLines = _wrapIndented(' ' * prefix.length, '${line.qtyMilli.asQuantity} ${line.unit.name} x ${line.unitPriceCents.asAmount}', _columnChars(paper, start: 0, width: _itemLabelWidth));
    final String indent = ' ' * prefix.length;
    return <int>[
      for (final String text in _wrapIndented(prefix, isExemptMarked ? '${line.description} *' : line.description, _lineChars(paper))) ...generator.text(text, styles: _label),
      if (line.note.isNotEmpty)
        for (final String text in _wrapIndented(indent, line.note, _lineChars(paper))) ...generator.text(text),
      if (line.serials.isNotEmpty)
        for (final String text in _wrapIndented(indent, 'SN ${line.serials.join(', ')}', _lineChars(paper))) ...generator.text(text),
      if (line.warrantyMonths > 0) ...generator.text('${indent}WARRANTY ${line.warrantyMonths} MONTHS'),
      for (final (int index, String text) in qtyLines.indexed)
        ...generator.row(<PosColumn>[PosColumn(text: text, styles: PosStyles.defaults(), width: _itemLabelWidth), PosColumn(text: index == 0 ? line.amountCents.asAmount : '', styles: _value, width: _itemAmountWidth)]),
    ];
  }

  static List<int> _totals(Generator generator, Sale sale, {required bool showsVat}) => <int>[
    ...generator.hr(),
    if (sale.discountCents > 0) ..._amount(generator, 'SUBTOTAL', sale.subtotalCents.asAmount, isBold: false),
    if (sale.discountCents > 0) ..._amount(generator, 'DISCOUNT', '-${sale.discountCents.asAmount}', isBold: false),
    ..._amount(generator, sale.isReturn ? 'REFUND' : 'TOTAL', sale.totalCents.asAmount, isBold: true),
    if (showsVat) ..._amount(generator, 'VAT ${TaxMode.vatRatePercent}% IN', sale.printableVatCents.asAmount, isBold: false),
    if (showsVat && sale.hasVatExemptLines) ...generator.text(_exemptNote),
    for (final Tender tender in sale.tenders) ..._amount(generator, _tenderLabel(tender, sale.isReturn), tender.amountCents.asAmount, isBold: false),
    if (sale.changeCents > 0) ..._amount(generator, 'CHANGE', sale.changeCents.asAmount, isBold: false),
    ...generator.hr(),
  ];

  static String _saleHeading(Sale sale, ShopProfile profile) {
    if (!sale.isReturn) return profile.taxMode.printsTaxInvoice ? _taxInvoiceHeading : _billHeading;
    return sale.tenders.any((Tender tender) => tender.method == PaymentMethod.credit) ? _creditNoteHeading : _returnHeading;
  }

  static String _tenderLabel(Tender tender, bool isReturn) {
    if (tender.reference.startsWith(Sale.exchangeReference)) return isReturn ? 'TO EXCHANGE' : 'EXCHANGE';
    if (isReturn) return tender.method == PaymentMethod.credit ? 'TO ACCOUNT' : 'PAID BACK';
    return tender.method == PaymentMethod.credit ? 'ON CREDIT' : tender.method.label.toUpperCase();
  }

  static List<int> _footer(Generator generator) => <int>[...generator.text(_thanks, styles: _centered), ...generator.feed(2), ...generator.cut()];

  static List<int> _pair(Generator generator, String label, String value, ThermalPaper paper) => <int>[
    for (final (int index, String line) in _wrap(value, _columnChars(paper, start: _metaLabelWidth, width: _metaValueWidth)).indexed)
      ...generator.row(<PosColumn>[PosColumn(text: index == 0 ? label : '', styles: _label, width: _metaLabelWidth), PosColumn(text: line, styles: _value, width: _metaValueWidth)]),
  ];

  static List<int> _amount(Generator generator, String label, String value, {required bool isBold}) =>
      generator.row(<PosColumn>[PosColumn(text: label, styles: _label, width: _totalLabelWidth), PosColumn(text: value, styles: isBold ? _valueBold : _value, width: _totalAmountWidth)]);

  static List<String> _wrapIndented(String prefix, String text, int width) => <String>[for (final (int index, String line) in _wrap(text, width - prefix.length).indexed) '${index == 0 ? prefix : ' ' * prefix.length}$line'];

  static List<String> _wrap(String text, int width) {
    final String source = text.trim();
    if (width < 1 || source.isEmpty) return <String>[source];
    final List<String> lines = <String>[];
    String current = '';
    for (final String word in source.split(RegExp(r'\s+'))) {
      String pending = word;
      while (pending.length > width) {
        if (current.isNotEmpty) {
          lines.add(current);
          current = '';
        }
        lines.add(pending.substring(0, width));
        pending = pending.substring(width);
      }
      if (pending.isEmpty) continue;
      if (current.isEmpty) {
        current = pending;
      } else if (current.length + 1 + pending.length <= width) {
        current = '$current $pending';
      } else {
        lines.add(current);
        current = pending;
      }
    }
    if (current.isNotEmpty) lines.add(current);
    return lines.isEmpty ? <String>[source] : lines;
  }

  static int _lineChars(ThermalPaper paper) => paper == ThermalPaper.mm58 ? _chars58 : _chars80;

  static int _columnChars(ThermalPaper paper, {required int start, required int width}) => (_lineChars(paper) * width - (start == 0 ? _firstColumnGapDots : _columnGapDots)) ~/ _charDots;

  static PaperSize _paperSize(ThermalPaper paper) => paper == ThermalPaper.mm58 ? PaperSize.mm58 : PaperSize.mm80;

  static PosStyles _shopNameStyle(ThermalPaper paper) =>
      paper == ThermalPaper.mm58 ? const PosStyles(align: PosAlign.center, bold: true) : const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2, width: PosTextSize.size2);
}

class _ThermalCodec extends Encoding {
  const _ThermalCodec();

  @override
  String get name => 'iso-8859-1';

  @override
  Converter<List<int>, String> get decoder => const Latin1Decoder(allowInvalid: true);

  @override
  Converter<String, List<int>> get encoder => const _ThermalEncoder();
}

class _ThermalEncoder extends Converter<String, List<int>> {
  static const int _latinMax = 0xFF;
  static const int _replacement = 0x3F;

  static const Map<int, int> _lookalikes = <int, int>{0x2010: 0x2D, 0x2011: 0x2D, 0x2012: 0x2D, 0x2013: 0x2D, 0x2014: 0x2D, 0x2018: 0x27, 0x2019: 0x27, 0x201A: 0x27, 0x201C: 0x22, 0x201D: 0x22, 0x201E: 0x22, 0x2022: 0x2A, 0x2212: 0x2D};

  const _ThermalEncoder();

  @override
  Uint8List convert(String input) => Uint8List.fromList(<int>[for (final int unit in input.codeUnits) unit > _latinMax ? _lookalikes[unit] ?? _replacement : unit]);
}
