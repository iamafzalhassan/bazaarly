import 'thermal_paper.dart';

class PrinterSettings {
  static const PrinterSettings empty = PrinterSettings(address: '', name: '', paper: ThermalPaper.mm80);

  final String address;
  final String name;

  final ThermalPaper paper;

  const PrinterSettings({required this.address, required this.name, required this.paper});

  bool get hasDevice => address.trim().isNotEmpty;

  PrinterSettings copyWith({String? address, String? name, ThermalPaper? paper}) => PrinterSettings(address: address ?? this.address, name: name ?? this.name, paper: paper ?? this.paper);

  @override
  String toString() => 'PrinterSettings($name, ${paper.label})';
}
