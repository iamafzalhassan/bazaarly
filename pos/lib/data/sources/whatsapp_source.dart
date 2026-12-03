import 'package:flutter/foundation.dart';

import '../../core/constants/app_channels.dart';
import 'browser_bridge.dart';

class WhatsAppSource {
  static const String countryCode = '94';

  Future<bool> open({required String phone, required String text}) async {
    final String digits = phone.replaceAll(RegExp('[^0-9]'), '');
    final String international = digits.startsWith('0') ? '$countryCode${digits.substring(1)}' : digits;
    try {
      if (kIsWeb) return BrowserBridge.openUrl('https://wa.me/$international?text=${Uri.encodeComponent(text)}');
      return await AppChannels.printer.invokeMethod<bool>('openWhatsApp', <String, String>{'phone': international, 'text': text}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
