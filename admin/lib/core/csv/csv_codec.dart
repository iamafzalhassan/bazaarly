abstract final class CsvCodec {
  static const String _byteOrderMark = '﻿';
  static const String _carriageReturn = '\r';
  static const String _comma = ',';
  static const String _lineFeed = '\n';
  static const String _quote = '"';

  static final RegExp _formulaStart = RegExp(r'^[=+\-@\t\r]');
  static final RegExp _number = RegExp(r'^-?[0-9]+(\.[0-9]+)?$');

  static String cents(int value) {
    final String sign = value < 0 ? '-' : '';
    final int amount = value.abs();
    return '$sign${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}';
  }

  static String encode(List<List<Object?>> rows) => '$_byteOrderMark${rows.map((List<Object?> row) => row.map(_field).join(_comma)).join('$_carriageReturn$_lineFeed')}$_carriageReturn$_lineFeed';

  static String _field(Object? value) {
    final String raw = value?.toString() ?? '';
    final String text = value is String && _formulaStart.hasMatch(raw) && !_number.hasMatch(raw) ? "'$raw" : raw;
    final bool needsQuotes = text.contains(_comma) || text.contains(_quote) || text.contains(_lineFeed) || text.contains(_carriageReturn);
    return needsQuotes ? '$_quote${text.replaceAll(_quote, '$_quote$_quote')}$_quote' : text;
  }
}
