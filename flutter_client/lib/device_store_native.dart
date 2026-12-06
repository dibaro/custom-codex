import 'package:flutter/services.dart';

const _channel = MethodChannel('dev.nulltogeek.codexremote/device');
Future<Map<String, dynamic>?> session() =>
    _channel.invokeMapMethod<String, dynamic>('session');
Future<void> saveSession(
  String endpoint,
  String username,
  String? token,
  int? expiresAt,
  String userId,
  bool reused,
) => _channel.invokeMethod('login', {
  'endpoint': endpoint,
  'username': username,
  'token': token,
  'expiresAt': expiresAt,
  'userId': userId,
  'reused': reused,
});
Future<void> clearSession() => _channel.invokeMethod('logout');
Future<String?> value(String scope, String key) =>
    _channel.invokeMethod('get', {'scope': scope, 'key': key});
Future<void> put(String scope, String key, String? value) =>
    _channel.invokeMethod('put', {'scope': scope, 'key': key, 'value': value});
Future<bool> compare(
  String scope,
  String key,
  String? before,
  String after,
) async =>
    await _channel.invokeMethod<bool>('compare', {
      'scope': scope,
      'key': key,
      'before': before,
      'value': after,
    }) ??
    false;
