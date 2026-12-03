import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../models/printer_settings.dart';
import '../../models/thermal_paper.dart';
import '../sources/bluetooth_printer_source.dart';
import '../sources/preferences_source.dart';

class PrinterRepository {
  final BluetoothPrinterSource _bluetooth;

  final PreferencesSource _preferences;

  String? _connectedAddress;

  PrinterRepository(this._bluetooth, this._preferences);

  PrinterSettings get settings => PrinterSettings(
    address: _preferences.getString(PreferencesSource.keyPrinterAddress) ?? '',
    name: _preferences.getString(PreferencesSource.keyPrinterName) ?? '',
    paper: ThermalPaper.fromName(_preferences.getString(PreferencesSource.keyPrinterPaper)),
  );

  Future<bool> isBluetoothReady() async {
    if (!await _bluetooth.isPermissionGranted() && !await _bluetooth.requestPermission()) return false;
    return _bluetooth.isBluetoothEnabled();
  }

  Future<List<BluetoothInfo>> pairedDevices() => _bluetooth.pairedDevices();

  Future<void> save(PrinterSettings settings) async {
    await _preferences.setString(PreferencesSource.keyPrinterAddress, settings.address);
    await _preferences.setString(PreferencesSource.keyPrinterName, settings.name);
    await _preferences.setString(PreferencesSource.keyPrinterPaper, settings.paper.name);
  }

  Future<bool> send(List<int> bytes) async {
    final PrinterSettings current = settings;
    if (!current.hasDevice) return false;
    if (await _isLinkedTo(current.address) && await _bluetooth.write(bytes)) return true;
    _connectedAddress = null;
    if (!await _bluetooth.connect(current.address)) return false;
    _connectedAddress = current.address;
    return _bluetooth.write(bytes);
  }

  Future<bool> _isLinkedTo(String address) async => _connectedAddress == address && await _bluetooth.isConnected();
}
