import 'dart:typed_data';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

/// Mobile / desktop: share sheet with an in-memory file.
Future<void> exportBytes({
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
  String? subject,
  Rect? originRect,
}) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType, name: fileName)],
      fileNameOverrides: [fileName],
      subject: subject,
      sharePositionOrigin: originRect,
    ),
  );
}
