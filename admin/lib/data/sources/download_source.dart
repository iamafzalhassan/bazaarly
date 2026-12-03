import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

class DownloadSource {
  static const Duration revokeDelay = Duration(minutes: 1);

  static const String mimeCsv = 'text/csv;charset=utf-8';

  void saveCsv({required String csv, required String fileName}) {
    final Uint8List bytes = Uint8List.fromList(utf8.encode(csv));
    final web.Blob blob = web.Blob(<JSAny>[bytes.toJS].toJS, web.BlobPropertyBag(type: mimeCsv));
    final String url = web.URL.createObjectURL(blob);
    final web.HTMLAnchorElement anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = fileName;
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    Timer(revokeDelay, () => web.URL.revokeObjectURL(url));
  }
}
