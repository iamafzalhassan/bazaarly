import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/constants/app_channels.dart';
import 'browser_bridge.dart';

class FileExportSource {
  static const String mimeCsv = 'text/csv';
  static const String mimeJson = 'application/json';

  Future<String?> saveCsv({required String csv, required String fileName}) => _save(bytes: Uint8List.fromList(utf8.encode(csv)), fileName: fileName, mimeType: mimeCsv);

  Future<String?> saveJson({required String fileName, required String json}) => _save(bytes: Uint8List.fromList(utf8.encode(json)), fileName: fileName, mimeType: mimeJson);

  Future<String?> _save({required Uint8List bytes, required String fileName, required String mimeType}) async {
    try {
      if (kIsWeb) return BrowserBridge.download(bytes: bytes, fileName: fileName, mimeType: mimeType) ? fileName : null;
      return await AppChannels.printer.invokeMethod<String>('saveToDownloads', <String, Object>{'bytes': bytes, 'fileName': fileName, 'mimeType': mimeType});
    } catch (_) {
      return null;
    }
  }
}
