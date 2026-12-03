import 'package:intl/intl.dart';

const int milliPerUnit = 1000;

final NumberFormat _lkrFormat = NumberFormat('#,##0.00', 'en_US');
final NumberFormat _quantityFormat = NumberFormat('#,##0.###', 'en_US');

extension CentsFormatting on int {
  String get asLkr => 'Rs. $asAmount';

  String get asAmount => _lkrFormat.format(this / 100);
}

extension MilliFormatting on int {
  String get asQuantity => _quantityFormat.format(this / milliPerUnit);
}

extension RupeeParsing on String {
  int? get asCentsOrNull {
    final double? rupees = double.tryParse(replaceAll(',', '').trim());
    return rupees == null || !(rupees * 100).isFinite ? null : (rupees * 100).round();
  }
}

extension QuantityParsing on String {
  int? get asMilliOrNull {
    final double? units = double.tryParse(replaceAll(',', '').trim());
    return units == null || !(units * milliPerUnit).isFinite ? null : (units * milliPerUnit).round();
  }
}

extension QtyFormatting on num {
  String get asQty => this == truncate() ? truncate().toString() : toString();
}
