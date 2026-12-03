import '../utils/background.dart';

abstract final class CsvCodec {
  static const int _backgroundRows = 2000;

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

  static Future<String> encodeInBackground(List<List<Object?>> rows) async => rows.length < _backgroundRows ? encode(rows) : runInBackground(() => encode(rows));

  static String encode(List<List<Object?>> rows) => '$_byteOrderMark${rows.map((List<Object?> row) => row.map(_field).join(_comma)).join('$_carriageReturn$_lineFeed')}$_carriageReturn$_lineFeed';

  static String milli(int value) {
    final String sign = value < 0 ? '-' : '';
    final int amount = value.abs();
    final String fraction = (amount % 1000).toString().padLeft(3, '0').replaceAll(RegExp(r'0+$'), '');
    return fraction.isEmpty ? '$sign${amount ~/ 1000}' : '$sign${amount ~/ 1000}.$fraction';
  }

  static List<List<String>> parse(String text) {
    final String source = text.startsWith(_byteOrderMark) ? text.substring(1) : text;
    final List<List<String>> rows = <List<String>>[];
    List<String> row = <String>[];
    final StringBuffer field = StringBuffer();
    bool isQuoted = false;
    bool hasField = false;
    for (int index = 0; index < source.length; index++) {
      final String char = source[index];
      if (isQuoted) {
        if (char != _quote) {
          field.write(char);
        } else if (index + 1 < source.length && source[index + 1] == _quote) {
          field.write(_quote);
          index++;
        } else {
          isQuoted = false;
        }
        continue;
      }
      switch (char) {
        case _quote:
          isQuoted = true;
          hasField = true;
        case _comma:
          row.add(field.toString());
          field.clear();
          hasField = true;
        case _carriageReturn || _lineFeed:
          if (char == _carriageReturn && index + 1 < source.length && source[index + 1] == _lineFeed) index++;
          if (hasField || field.isNotEmpty) {
            row.add(field.toString());
            rows.add(row);
          }
          row = <String>[];
          field.clear();
          hasField = false;
        default:
          field.write(char);
          hasField = true;
      }
    }
    if (hasField || field.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }

  static String _field(Object? value) {
    final String raw = value?.toString() ?? '';
    final String text = value is String && _formulaStart.hasMatch(raw) && !_number.hasMatch(raw) ? "'$raw" : raw;
    final bool needsQuotes = text.contains(_comma) || text.contains(_quote) || text.contains(_lineFeed) || text.contains(_carriageReturn);
    return needsQuotes ? '$_quote${text.replaceAll(_quote, '$_quote$_quote')}$_quote' : text;
  }
}
