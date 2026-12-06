import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'transport_errors.dart';

bool get browserSession => false;
String? get webApkVersion => null;
bool get androidWebView => false;
void checkApkUpdate() =>
    throw UnsupportedError('Available in Custom Codex Web on Android');

Future<http.StreamedResponse> publicImageRequest(
  http.Client httpClient,
  Uri uri,
) => httpClient.send(http.Request('GET', uri)..followRedirects = false);

Future<WebSocketChannel> openSocket(
  Uri uri,
  String? token,
  Duration timeout,
) async {
  final client = HttpClient()..connectionTimeout = timeout;
  // Control the HTTP upgrade so credentials are never forwarded by redirects.
  Future<WebSocketChannel> upgrade() async {
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    final random = Random.secure();
    final key = base64.encode(List.generate(16, (_) => random.nextInt(256)));
    request.headers
      ..set('Upgrade', 'websocket')
      ..set('Connection', 'Upgrade')
      ..set('Sec-WebSocket-Version', '13')
      ..set('Sec-WebSocket-Key', key);
    if (token != null) request.headers.set('Authorization', 'Bearer $token');
    final response = await request.close();
    if (response.statusCode == 401) throw const SessionExpired();
    final accept = base64.encode(
      sha1
          .convert(ascii.encode('${key}258EAFA5-E914-47DA-95CA-C5AB0DC85B11'))
          .bytes,
    );
    if (response.statusCode != 101 ||
        response.headers.value('upgrade')?.toLowerCase() != 'websocket' ||
        !(response.headers.value('connection') ?? '')
            .toLowerCase()
            .split(',')
            .any((v) => v.trim() == 'upgrade') ||
        response.headers.value('sec-websocket-accept') != accept) {
      throw const BridgeException(
        'The host rejected the WebSocket connection.',
      );
    }
    final socket = WebSocket.fromUpgradedSocket(
      await response.detachSocket(),
      serverSide: false,
    )..pingInterval = const Duration(seconds: 20);
    return IOWebSocketChannel(socket);
  }

  try {
    return await upgrade().timeout(timeout);
  } finally {
    client.close(force: true);
  }
}
