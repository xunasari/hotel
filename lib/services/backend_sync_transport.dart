import 'dart:async';

import 'backend_sync_transport_io.dart'
    if (dart.library.js_interop) 'backend_sync_transport_web.dart' as impl;

class TransportHttpResponse {
  final int statusCode;
  final String body;

  const TransportHttpResponse({
    required this.statusCode,
    required this.body,
  });
}

abstract class SyncWebSocketConnection {
  Stream<String> get messages;
  void sendText(String text);
  Future<void> close();
}

abstract class BackendSyncTransport {
  Future<TransportHttpResponse> sendHttp({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration connectionTimeout,
    required Duration requestTimeout,
  });

  Future<SyncWebSocketConnection> connectWebSocket(
    Uri uri, {
    required Duration timeout,
  });
}

BackendSyncTransport createBackendSyncTransport() => impl.createPlatformTransport();
