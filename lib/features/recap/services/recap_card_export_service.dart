import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'recap_card_export_stub.dart'
    if (dart.library.js_interop) 'recap_card_export_web.dart'
    if (dart.library.io) 'recap_card_export_io.dart'
    as impl;

/// Captures a [RepaintBoundary] widget to PNG bytes and exports it locally
/// without uploading any data to external services.
abstract final class RecapCardExportService {
  static Future<Uint8List> capturePng(
    GlobalKey boundaryKey, {
    double pixelRatio = 2.0,
  }) async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Recap card boundary is not mounted.');
    }
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Unable to encode recap card PNG.');
    }
    return byteData.buffer.asUint8List();
  }

  static Future<String> exportBoundaryToPng({
    required GlobalKey boundaryKey,
    required String filename,
  }) async {
    final bytes = await capturePng(boundaryKey);
    return impl.exportRecapPngBytes(pngBytes: bytes, filename: filename);
  }
}
