import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

void downloadCsv(Uint8List bytes, String filename) {
  final blob = web.Blob(
      [bytes.toJS].toJS, web.BlobPropertyBag(type: 'text/csv;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  link.click();
  Timer(const Duration(seconds: 1), () => web.URL.revokeObjectURL(url));
}
