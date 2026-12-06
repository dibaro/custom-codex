import 'dart:js_interop';
import 'dart:typed_data';

@JS('customCodexFile')
external JSPromise<JSAny?> _file(
  JSString name,
  JSString mime,
  JSUint8Array bytes,
  JSBoolean preview,
);

Future<void> handleFile(
  String name,
  String mime,
  Uint8List bytes, {
  bool preview = false,
}) async {
  await _file(name.toJS, mime.toJS, bytes.toJS, preview.toJS).toDart;
}
