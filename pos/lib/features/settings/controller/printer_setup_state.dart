import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../models/printer_settings.dart';

class PrinterSetupState {
  final bool isLoading;
  final bool isTesting;

  final List<BluetoothInfo> devices;

  final PrinterSettings settings;

  const PrinterSetupState({required this.isLoading, required this.isTesting, required this.devices, required this.settings});

  PrinterSetupState copyWith({bool? isLoading, bool? isTesting, List<BluetoothInfo>? devices, PrinterSettings? settings}) =>
      PrinterSetupState(isLoading: isLoading ?? this.isLoading, isTesting: isTesting ?? this.isTesting, devices: devices ?? this.devices, settings: settings ?? this.settings);
}
