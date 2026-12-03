import '../data/repositories/printer_repository.dart';
import '../escpos/label_builder.dart';
import 'print_outcome.dart';

class LabelPrinter {
  final PrinterRepository _printers;

  LabelPrinter(this._printers);

  Future<PrintOutcome> print({int copies = 1, required String shopName, required List<ItemLabel> labels}) async {
    if (!_printers.settings.hasDevice) return PrintOutcome.noPrinterSelected;
    try {
      if (!await _printers.isBluetoothReady()) return PrintOutcome.bluetoothUnavailable;
      final List<int> bytes = await LabelBuilder.build(copies: copies, labels: labels, paper: _printers.settings.paper, shopName: shopName);
      return await _printers.send(bytes) ? PrintOutcome.sent : PrintOutcome.connectFailed;
    } catch (_) {
      return PrintOutcome.connectFailed;
    }
  }
}

extension LabelOutcomeMessage on PrintOutcome {
  String labelMessage(int count) => switch (this) {
    PrintOutcome.sent => '$count ${count == 1 ? 'label' : 'labels'} sent to the printer',
    PrintOutcome.noPrinterSelected => 'No printer is chosen yet. Pick your paired printer in Settings.',
    PrintOutcome.bluetoothUnavailable => 'Bluetooth is off or not allowed. Turn it on and try again.',
    PrintOutcome.connectFailed => 'The printer could not be reached. Check it is on and paired, then try again.',
  };
}
