import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'file_export_io.dart' if (dart.library.js_interop) 'file_export_web.dart'
    as impl;

/// Hands a generated text file (e.g. a CSV) to the user:
/// - **web**: a normal browser download (Blob + `<a download>`), no prompt;
/// - **mobile / desktop**: the platform share sheet via `share_plus`, built
///   from in-memory bytes — no file-system or storage permission needed.
///
/// [origin] is the widget that triggered the export; iPad needs its rect to
/// anchor the share popover.
Future<void> exportTextFile({
  required String fileName,
  required String content,
  required String mimeType,
  String? subject,
  BuildContext? origin,
}) {
  final bytes = Uint8List.fromList(utf8.encode(content));
  Rect? originRect;
  final box = origin?.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    originRect = box.localToGlobal(Offset.zero) & box.size;
  }
  return impl.exportBytes(
    fileName: fileName,
    bytes: bytes,
    mimeType: mimeType,
    subject: subject,
    originRect: originRect,
  );
}
