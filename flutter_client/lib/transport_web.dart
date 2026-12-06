import 'dart:async';
import 'dart:js_interop';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;
import 'package:web_socket_channel/web_socket_channel.dart';

bool get browserSession => true;
String? get webApkVersion => RegExp(
  r' CustomCodexWeb/([0-9.]+)(?: |$)',
).firstMatch(web.window.navigator.userAgent)?.group(1);
bool get androidWebView =>
    web.window.navigator.userAgent.contains('Android') &&
    web.window.navigator.userAgent.contains('; wv)');
void checkApkUpdate() => web.window.location.assign('/mobile/check-update');

Future<WebSocketChannel> openSocket(
  Uri uri,
  String? token,
  Duration timeout,
) async {
  final channel = WebSocketChannel.connect(
    uri.replace(scheme: uri.scheme == 'https' ? 'wss' : 'ws'),
  );
  try {
    await channel.ready.timeout(timeout);
    return channel;
  } catch (_) {
    unawaited(channel.sink.close());
    rethrow;
  }
}

/// Explicitly omit cookies even for a public image URL on the app's origin.
Future<http.StreamedResponse> publicImageRequest(http.Client _, Uri uri) async {
  final abort = web.AbortController();
  final timer = Timer(const Duration(seconds: 30), () => abort.abort());
  try {
    final response = await web.window
        .fetch(
          uri.toString().toJS,
          web.RequestInit(
            credentials: 'omit',
            redirect: 'error',
            referrerPolicy: 'no-referrer',
            signal: abort.signal,
          ),
        )
        .toDart;
    Stream<List<int>> read() async* {
      try {
        final body = response.body;
        if (body == null) return;
        final reader = body.getReader() as web.ReadableStreamDefaultReader;
        while (true) {
          final part = await reader.read().toDart;
          if (part.done) break;
          yield (part.value as JSUint8Array).toDart;
        }
      } finally {
        timer.cancel();
        abort.abort();
      }
    }

    return http.StreamedResponse(
      read(),
      response.status,
      headers: {'content-type': response.headers.get('content-type') ?? ''},
      contentLength: int.tryParse(response.headers.get('content-length') ?? ''),
    );
  } catch (_) {
    timer.cancel();
    abort.abort();
    rethrow;
  }
}
