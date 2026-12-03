import 'package:flutter/foundation.dart';

import '../../core/constants/app_channels.dart';
import 'browser_bridge.dart';

class FileImportSource {
  static const List<String> mimeCsv = <String>['text/csv', 'text/comma-separated-values', 'text/plain', 'application/vnd.ms-excel'];
  static const List<String> mimeJson = <String>['application/json', 'application/octet-stream', 'text/plain'];

  Future<Uint8List?> pickBytes({required List<String> mimeTypes}) => kIsWeb ? BrowserBridge.pickFile(mimeTypes: mimeTypes) : AppChannels.printer.invokeMethod<Uint8List>('openDocument', <String, Object>{'mimeTypes': mimeTypes});
}
