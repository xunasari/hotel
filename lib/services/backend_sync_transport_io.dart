import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'backend_sync_transport.dart';

class _IoWebSocketConnection implements SyncWebSocketConnection {
  final WebSocket _socket;
  final StreamController<String> _controller = StreamController<String>.broadcast();
  late final StreamSubscription _sub;

  _IoWebSocketConnection(this._socket) {
    _sub = _socket.listen(
      (raw) {
        if (!_controller.isClosed) {
          _controller.add(raw.toString());
        }
      },
      onDone: () {
        if (!_controller.isClosed) {
          _controller.close();
        }
      },
      onError: (Object err, StackTrace st) {
        if (!_controller.isClosed) {
          _controller.addError(err, st);
          _controller.close();
        }
      },
      cancelOnError: true,
    );
  }

  @override
  Stream<String> get messages => _controller.stream;

  @override
  void sendText(String text) {
    _socket.add(text);
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    try {
      await _socket.close();
    } catch (_) {}
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }
}

class _IoBackendSyncTransport implements BackendSyncTransport {
  @override
  Future<TransportHttpResponse> sendHttp({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration connectionTimeout,
    required Duration requestTimeout,
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = connectionTimeout;
      final request = await client.openUrl(method, uri).timeout(requestTimeout);
      headers.forEach((k, v) => request.headers.set(k, v));

      if (body != null) {
        request.add(utf8.encode(body));
      }

      final response = await request.close().timeout(requestTimeout);
      final rawBody = await response.transform(utf8.decoder).join();
      return TransportHttpResponse(
        statusCode: response.statusCode,
        body: rawBody,
      );
    } finally {
      client?.close(force: true);
    }
  }

  @override
  Future<SyncWebSocketConnection> connectWebSocket(
    Uri uri, {
    required Duration timeout,
  }) async {
    final socket = await WebSocket.connect(uri.toString()).timeout(timeout);
    return _IoWebSocketConnection(socket);
  }
}

BackendSyncTransport createPlatformTransport() => _IoBackendSyncTransport();
