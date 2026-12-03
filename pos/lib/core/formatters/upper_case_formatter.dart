import 'package:flutter/services.dart';

class UpperCaseFormatter extends TextInputFormatter {
  const UpperCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final String upper = newValue.text.toUpperCase();
    if (upper.length == newValue.text.length) return newValue.copyWith(text: upper);
    return TextEditingValue(
      text: upper,
      selection: TextSelection.collapsed(offset: upper.length),
    );
  }
}
