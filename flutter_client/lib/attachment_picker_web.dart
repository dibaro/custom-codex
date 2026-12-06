import 'dart:async';
import 'dart:js_interop';

import 'package:file_picker/file_picker.dart';
import 'package:web/web.dart';

bool get canCaptureAttachment {
  final agent = window.navigator.userAgent;
  if (agent.contains('CustomCodexCamera/1')) return true;
  if (agent.contains('CustomCodexWeb/') || agent.contains('; wv')) return false;
  return RegExp(r'Android|iPhone|iPad|iPod').hasMatch(agent) ||
      (agent.contains('Macintosh') && window.navigator.maxTouchPoints > 1);
}

Future<List<PlatformFile>> pickAttachments({
  required bool imagesOnly,
  required bool capture,
}) async {
  final input = HTMLInputElement()
    ..type = 'file'
    ..accept = imagesOnly ? 'image/*' : ''
    ..multiple = !capture;
  if (capture) input.setAttribute('capture', 'environment');
  input.style.display = 'none';
  final result = Completer<List<PlatformFile>>();
  Timer? focusFallback;
  final handleFocus = ((Event _) {
    // Older Android WebViews do not dispatch the input's cancel event.
    focusFallback ??= Timer(const Duration(seconds: 1), () {
      if (!result.isCompleted) result.complete(const []);
    });
  }).toJS;
  input.onchange = ((Event _) {
    if (result.isCompleted) return;
    final files = input.files;
    result.complete([
      for (var index = 0; index < (files?.length ?? 0); index++)
        if (files!.item(index) case final file?)
          PlatformFile(
            name: file.name,
            size: file.size,
            readStream: _read(file),
          ),
    ]);
  }).toJS;
  input.oncancel = ((Event _) {
    if (!result.isCompleted) result.complete(const []);
  }).toJS;
  window.addEventListener('focus', handleFocus);
  document.body!.appendChild(input);
  try {
    input.click();
    return await result.future;
  } finally {
    focusFallback?.cancel();
    window.removeEventListener('focus', handleFocus);
    input.remove();
  }
}

Stream<List<int>> _read(File file) async* {
  final bytes = await file.arrayBuffer().toDart;
  yield bytes.toDart.asUint8List();
}
