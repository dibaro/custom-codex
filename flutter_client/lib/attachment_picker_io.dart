import 'package:file_picker/file_picker.dart';

bool get canCaptureAttachment => false;

Future<List<PlatformFile>> pickAttachments({
  required bool imagesOnly,
  required bool capture,
}) async {
  final result = await FilePicker.platform.pickFiles(
    type: imagesOnly ? FileType.image : FileType.any,
    allowMultiple: true,
    withReadStream: true,
  );
  return result?.files ?? [];
}
