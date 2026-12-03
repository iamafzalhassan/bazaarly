import '../../../core/extensions/number_formatting.dart';
import '../../../models/cart_line.dart';

extension CartLineSerials on CartLine {
  bool get needsSerials => missingSerials != 0;
  bool get tracksSerials => item?.tracksSerials == true && item?.isDecimal == false;

  int get missingSerials => tracksSerials ? serialUnits - serials.length : 0;
  int get serialUnits => baseQtyMilli ~/ milliPerUnit;

  String get serialStatus {
    final int missing = missingSerials;
    if (missing > 0) return '$missing ${missing == 1 ? 'SERIAL' : 'SERIALS'} MISSING';
    if (missing < 0) return '${-missing} EXTRA ${missing == -1 ? 'SERIAL' : 'SERIALS'}';
    return 'SERIAL';
  }
}
