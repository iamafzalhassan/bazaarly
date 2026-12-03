import '../data/repositories/printer_repository.dart';
import '../escpos/thermal_bill_builder.dart';
import '../models/customer_account.dart';
import '../models/day_close.dart';
import '../models/ledger_entry.dart';
import '../models/repair_job.dart';
import '../models/sale.dart';
import '../models/shop_profile.dart';
import '../models/tender.dart';
import 'print_outcome.dart';

class BillPrinter {
  final PrinterRepository _printers;

  Future<void> _queue = Future<void>.value();

  BillPrinter(this._printers);

  Future<PrintOutcome> printSale({int? balanceCents, required ShopProfile profile, required Sale sale}) => _send(() => ThermalBillBuilder.build(balanceCents: balanceCents, paper: _printers.settings.paper, profile: profile, sale: sale));

  Future<PrintOutcome> printDayClose({required DayClose close, required ShopProfile profile}) => _send(() => ThermalBillBuilder.buildDayClose(close: close, paper: _printers.settings.paper, profile: profile));

  Future<PrintOutcome> printJob({required RepairJob job, required ShopProfile profile}) => _send(() => ThermalBillBuilder.buildJobSlip(job: job, paper: _printers.settings.paper, profile: profile));

  Future<PrintOutcome> printQuote({required ShopProfile profile, required Sale sale, DateTime? validUntil}) =>
      _send(() => ThermalBillBuilder.build(isQuote: true, paper: _printers.settings.paper, profile: profile, sale: sale, validUntil: validUntil));

  Future<PrintOutcome> printReceipt({required CustomerAccount account, required ShopProfile profile, required DateTime receivedAt, required Tender tender}) =>
      _send(() => ThermalBillBuilder.buildPaymentReceipt(account: account, paper: _printers.settings.paper, profile: profile, receivedAt: receivedAt, tender: tender));

  Future<PrintOutcome> printStatement({required CustomerAccount account, required List<LedgerEntry> entries, required ShopProfile profile}) =>
      _send(() => ThermalBillBuilder.buildStatement(account: account, entries: entries, paper: _printers.settings.paper, profile: profile));

  Future<PrintOutcome> printTest({required ShopProfile profile}) => _send(() => ThermalBillBuilder.buildTest(paper: _printers.settings.paper, profile: profile));

  Future<PrintOutcome> _send(Future<List<int>> Function() build) {
    final Future<PrintOutcome> outcome = _queue.then((void _) => _sendNow(build));
    _queue = outcome.then<void>((PrintOutcome _) {});
    return outcome;
  }

  Future<PrintOutcome> _sendNow(Future<List<int>> Function() build) async {
    if (!_printers.settings.hasDevice) return PrintOutcome.noPrinterSelected;
    try {
      if (!await _printers.isBluetoothReady()) return PrintOutcome.bluetoothUnavailable;
      return await _printers.send(await build()) ? PrintOutcome.sent : PrintOutcome.connectFailed;
    } catch (_) {
      return PrintOutcome.connectFailed;
    }
  }
}
