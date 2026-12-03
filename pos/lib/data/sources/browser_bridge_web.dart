import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

abstract final class BrowserBridge {
  static const List<String> _extensions = <String>['.csv', '.json', '.txt'];

  static bool download({required Uint8List bytes, required String fileName, required String mimeType}) {
    final web.Blob blob = web.Blob(<JSAny>[bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType));
    final String url = web.URL.createObjectURL(blob);
    final web.HTMLAnchorElement anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = fileName;
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    return true;
  }

  static bool openUrl(String url) {
    web.window.open(url, '_blank');
    return true;
  }

  static Future<Uint8List?> pickFile({required List<String> mimeTypes}) {
    final Completer<Uint8List?> completer = Completer<Uint8List?>();
    final web.HTMLInputElement input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = <String>[...mimeTypes, ..._extensions].join(',');
    input.addEventListener(
      'change',
      ((web.Event _) {
        final web.File? file = input.files?.item(0);
        if (file == null) {
          if (!completer.isCompleted) completer.complete(null);
          return;
        }
        file.arrayBuffer().toDart.then(
          (JSArrayBuffer buffer) {
            if (!completer.isCompleted) completer.complete(buffer.toDart.asUint8List());
          },
          onError: (Object _) {
            if (!completer.isCompleted) completer.complete(null);
          },
        );
      }).toJS,
    );
    input.addEventListener(
      'cancel',
      ((web.Event _) {
        if (!completer.isCompleted) completer.complete(null);
      }).toJS,
    );
    input.click();
    return completer.future;
  }
}
