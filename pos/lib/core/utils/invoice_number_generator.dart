abstract final class InvoiceNumberGenerator {
  static const int _padWidth = 4;

  static String build({required int sequence, required String deviceId, required String prefix}) => '$prefix-$deviceId-${sequence.toString().padLeft(_padWidth, '0')}';
}
