import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

final Future<web.IDBDatabase> _database = _open();
const _storeName = 'accounts';

Future<web.IDBDatabase> _open() {
  final request = web.window.indexedDB.open('custom-codex', 1);
  request.onupgradeneeded = ((web.Event _) {
    final database = request.result as web.IDBDatabase;
    if (!database.objectStoreNames.contains(_storeName)) {
      database.createObjectStore(_storeName);
    }
  }).toJS;
  return _result(request).then((value) => value as web.IDBDatabase);
}

Future<JSAny?> _result(web.IDBRequest request) {
  final result = Completer<JSAny?>();
  request.onsuccess = ((web.Event _) => result.complete(request.result)).toJS;
  request.onerror = ((web.Event _) => result.completeError(
    StateError(request.error?.message ?? 'Browser storage request failed.'),
  )).toJS;
  return result.future;
}

Future<void> _completed(web.IDBTransaction transaction) {
  final result = Completer<void>();
  transaction.oncomplete = ((web.Event _) => result.complete()).toJS;
  transaction.onabort = ((web.Event _) => result.completeError(
    StateError(
      transaction.error?.message ?? 'Browser storage transaction was canceled.',
    ),
  )).toJS;
  return result.future;
}

JSString _key(String scope, String key) => jsonEncode([scope, key]).toJS;

Future<Map<String, dynamic>?> session() async {
  final raw = await value('device', 'identity');
  return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
}

Future<void> saveSession(
  String endpoint,
  String username,
  String? token,
  int? expiresAt,
  String userId,
  bool reused,
) => put(
  'device',
  'identity',
  jsonEncode({
    'endpoint': endpoint,
    'username': username,
    'userId': userId,
    'expiresAt': expiresAt,
  }),
);

Future<void> clearSession() => put('device', 'identity', null);

Future<String?> value(String scope, String key) async {
  final store = (await _database)
      .transaction(_storeName.toJS, 'readonly')
      .objectStore(_storeName);
  final result = await _result(store.get(_key(scope, key)));
  return (result as JSString?)?.toDart;
}

Future<void> put(String scope, String key, String? value) async {
  final transaction = (await _database).transaction(
    _storeName.toJS,
    'readwrite',
  );
  final completion = _completed(transaction);
  final store = transaction.objectStore(_storeName), id = _key(scope, key);
  if (value == null) {
    store.delete(id);
  } else {
    store.put(value.toJS, id);
  }
  await completion;
}

Future<bool> compare(
  String scope,
  String key,
  String? before,
  String after,
) async {
  final transaction = (await _database).transaction(
    _storeName.toJS,
    'readwrite',
  );
  final completion = _completed(transaction);
  final store = transaction.objectStore(_storeName), id = _key(scope, key);
  final request = store.get(id);
  var matches = false;
  request.onsuccess = ((web.Event _) {
    matches = (request.result as JSString?)?.toDart == before;
    if (matches) store.put(after.toJS, id);
  }).toJS;
  await completion;
  return matches;
}
