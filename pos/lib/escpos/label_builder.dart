import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../core/extensions/number_formatting.dart';
import '../models/thermal_paper.dart';

class ItemLabel {
  final int priceCents;

  final String code;
  final String name;
  final String unitName;

  const ItemLabel({required this.priceCents, required this.code, required this.name, required this.unitName});
}

abstract final class LabelBuilder {
  static const int _asciiMax = 0x7E;
  static const int _asciiMin = 0x20;
  static const int _barcodeHeight = 80;
  static const int _code128Prefix = 3;
  static const int _dots58 = 384;
  static const int _dots80 = 576;
  static const int _latinMax = 0xFF;
  static const int _maxDataLength = 64;
  static const int _maxModuleWidth = 3;
  static const int _minNumericLength = 4;
  static const int _modulesPerChar = 11;
  static const int _nine = 0x39;
  static const int _quietModules = 22;
  static const int _zero = 0x30;

  static const String _escape = '{';
  static const String _replacement = '?';
  static const String _setB = '{B';
  static const String _setC = '{C';

  static const PosStyles _centered = PosStyles(align: PosAlign.center);
  static const PosStyles _centeredBold = PosStyles(align: PosAlign.center, bold: true);
  static const PosStyles _price = PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2, width: PosTextSize.size2);

  static Future<CapabilityProfile>? _capabilities;

  static Future<List<int>> build({int copies = 1, required String shopName, required List<ItemLabel> labels, required ThermalPaper paper}) async {
    final Generator generator = Generator(paper == ThermalPaper.mm58 ? PaperSize.mm58 : PaperSize.mm80, await (_capabilities ??= CapabilityProfile.load()));
    return <int>[
      ...generator.reset(),
      for (final ItemLabel label in labels)
        for (int copy = 0; copy < copies; copy++) ..._label(generator, label, shopName, paper),
    ];
  }

  static String barcodeData(String code) => code.length <= _maxDataLength && code.codeUnits.every((int unit) => unit >= _asciiMin && unit <= _asciiMax) ? code : '';

  static List<int> _label(Generator generator, ItemLabel label, String shopName, ThermalPaper paper) {
    final String data = barcodeData(label.code);
    return <int>[
      if (shopName.isNotEmpty) ...generator.text(_latin(shopName), styles: _centered),
      ...generator.text(_latin(label.name), styles: _centeredBold),
      ...generator.text(_latin('${label.priceCents.asLkr} / ${label.unitName}'), styles: _price),
      if (data.isNotEmpty) ...generator.barcode(Barcode.code128(_code128(data)), height: _barcodeHeight, width: _moduleWidth(_symbolCount(data), paper)),
      ...generator.feed(1),
      ...generator.cut(),
    ];
  }

  static String _latin(String text) => text.codeUnits.map((int unit) => unit > _latinMax ? _replacement : String.fromCharCode(unit)).join();

  static List<String> _code128(String data) {
    if (!_isNumeric(data)) return <String>[..._setB.split(''), ...data.replaceAll(_escape, '$_escape$_escape').split('')];
    final int pairedLength = data.length - data.length % 2;
    return <String>[
      ..._setC.split(''),
      for (int index = 0; index < pairedLength; index += 2) String.fromCharCode(int.parse(data.substring(index, index + 2))),
      if (pairedLength < data.length) ...<String>[..._setB.split(''), data[pairedLength]],
    ];
  }

  static int _symbolCount(String data) => _isNumeric(data) ? data.length ~/ 2 + data.length % 2 * 2 : data.length;

  static bool _isNumeric(String data) => data.length >= _minNumericLength && data.codeUnits.every((int unit) => unit >= _zero && unit <= _nine);

  static int _moduleWidth(int symbols, ThermalPaper paper) {
    final int modules = (symbols + _code128Prefix) * _modulesPerChar + _quietModules;
    return ((paper == ThermalPaper.mm58 ? _dots58 : _dots80) ~/ modules).clamp(1, _maxModuleWidth);
  }
}
