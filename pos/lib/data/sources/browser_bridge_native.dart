import 'dart:typed_data';

abstract final class BrowserBridge {
  static bool download({required Uint8List bytes, required String fileName, required String mimeType}) => throw UnsupportedError('Browser download is web only');

  static bool openUrl(String url) => throw UnsupportedError('Browser tabs are web only');

  static Future<Uint8List?> pickFile({required List<String> mimeTypes}) => throw UnsupportedError('Browser file picker is web only');
}
