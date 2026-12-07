import 'dart:io';
import 'dart:typed_data';

Future<String> exportRecapPngBytes({
  required Uint8List pngBytes,
  required String filename,
}) async {
  final dir = await Directory.systemTemp.createTemp('64trace_recap_');
  final file = File('${dir.path}${Platform.pathSeparator}$filename');
  await file.writeAsBytes(pngBytes, flush: true);
  return 'Saved PNG to ${file.path}';
}
