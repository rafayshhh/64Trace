import 'dart:typed_data';

Future<String> exportRecapPngBytes({
  required Uint8List pngBytes,
  required String filename,
}) {
  throw UnsupportedError('PNG export is not supported on this platform.');
}
