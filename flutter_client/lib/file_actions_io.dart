import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

Future<void> handleFile(
  String name,
  String mime,
  Uint8List bytes, {
  bool preview = false,
}) async {
  await FilePicker.platform.saveFile(fileName: name, bytes: bytes);
}
