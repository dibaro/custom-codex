class BridgeException implements Exception {
  const BridgeException(this.message);
  final String message;
  @override
  String toString() => message;
}

class BridgeHttpException extends BridgeException {
  BridgeHttpException(this.statusCode, [String? detail])
    : super(detail ?? 'Host returned HTTP $statusCode.');
  final int statusCode;
}

class BridgeRpcException extends BridgeException {
  const BridgeRpcException(this.code, super.message);
  final int code;
}

class SessionExpired extends BridgeException {
  const SessionExpired() : super('Your session expired. Sign in again.');
}

class AmbiguousDelivery extends BridgeException {
  const AmbiguousDelivery()
    : super('Connection lost. Check chat history before resending.');
}
