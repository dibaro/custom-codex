import 'device_store_native.dart'
    if (dart.library.js_interop) 'device_store_web.dart'
    as platform;

class DeviceStore {
  static Future<Map<String, dynamic>?> session() => platform.session();
  static Future<void> saveSession(
    String endpoint,
    String username,
    String? token,
    int? expiresAt,
    String userId, {
    bool reused = false,
  }) => platform.saveSession(
    endpoint,
    username,
    token,
    expiresAt,
    userId,
    reused,
  );
  static Future<void> clearSession() => platform.clearSession();
  static Future<String?> value(String scope, String key) =>
      platform.value(scope, key);
  static Future<void> put(String scope, String key, String? value) =>
      platform.put(scope, key, value);
  static Future<String> draft(String scope, String id) async =>
      await value(scope, 'draft:$id') ?? '';
  static Future<void> saveDraft(String scope, String id, String text) =>
      put(scope, 'draft:$id', text);
  static Future<bool> compare(
    String scope,
    String key,
    String? before,
    String after,
  ) => platform.compare(scope, key, before, after);
}
