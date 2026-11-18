import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui';

import 'package:web/web.dart' as web;

/// Web: trigger a plain browser download of [bytes] as [fileName].
Future<void> exportBytes({
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
  String? subject,
  Rect? originRect,
}) async {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  // Revoke a moment later: revoking synchronously can cancel the download
  // in some browsers before it has started reading the blob.
  Future<void>.delayed(const Duration(seconds: 1), () => web.URL.revokeObjectURL(url));
}
