import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../app/providers.dart';
import '../../../models/printer_settings.dart';
import '../../../models/thermal_paper.dart';
import '../../../printing/print_outcome.dart';
import 'printer_setup_state.dart';

class PrinterController extends Notifier<PrinterSetupState> {
  Future<bool> refreshDevices() async {
    state = state.copyWith(isLoading: true);
    final bool isReady = await ref.read(printerRepositoryProvider).isBluetoothReady();
    final List<BluetoothInfo> devices = isReady ? await ref.read(printerRepositoryProvider).pairedDevices() : <BluetoothInfo>[];
    state = state.copyWith(devices: devices, isLoading: false);
    return isReady;
  }

  Future<void> selectDevice(BluetoothInfo device) => _save(state.settings.copyWith(address: device.macAdress, name: device.name));

  Future<void> selectPaper(ThermalPaper paper) => _save(state.settings.copyWith(paper: paper));

  Future<PrintOutcome> printTest() async {
    state = state.copyWith(isTesting: true);
    final PrintOutcome outcome = await ref.read(billPrinterProvider).printTest(profile: ref.read(settingsControllerProvider));
    state = state.copyWith(isTesting: false);
    return outcome;
  }

  Future<void> _save(PrinterSettings settings) async {
    await ref.read(printerRepositoryProvider).save(settings);
    state = state.copyWith(settings: settings);
  }

  @override
  PrinterSetupState build() => PrinterSetupState(isLoading: false, isTesting: false, devices: const <BluetoothInfo>[], settings: ref.read(printerRepositoryProvider).settings);
}
