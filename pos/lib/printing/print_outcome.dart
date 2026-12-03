enum PrintOutcome {
  sent,
  noPrinterSelected,
  bluetoothUnavailable,
  connectFailed;

  bool get isSent => this == PrintOutcome.sent;

  String get testMessage => switch (this) {
    PrintOutcome.sent => 'Test bill sent. Check the paper.',
    PrintOutcome.noPrinterSelected => 'Pick a paired printer first.',
    PrintOutcome.bluetoothUnavailable => 'Bluetooth is off or not allowed. Turn it on and try again.',
    PrintOutcome.connectFailed => 'The printer could not be reached. Check it is on and paired, then try again.',
  };

  String message(String billNumber) => switch (this) {
    PrintOutcome.sent => '',
    PrintOutcome.noPrinterSelected => 'Bill $billNumber is saved but no printer is chosen yet. Pick your paired printer in Settings.',
    PrintOutcome.bluetoothUnavailable => 'Bill $billNumber is saved but Bluetooth is off or not allowed. Turn Bluetooth on and print again.',
    PrintOutcome.connectFailed => 'Bill $billNumber is saved but the printer could not be reached. Check it is on and paired, then print again.',
  };
}
