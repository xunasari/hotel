import 'dart:async';
import 'dart:js_interop';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'backend_sync_transport.dart';

class _WebSocketConnection implements SyncWebSocketConnection {
  final web.WebSocket _socket;
  final StreamController<String> _controller = StreamController<String>.broadcast();
  bool _closed = false;

  _WebSocketConnection(this._socket) {
    _socket.onmessage = ((web.MessageEvent event) {
      if (_closed || _controller.isClosed) return;
      final data = event.data;
      if (data.isA<JSString>()) {
        _controller.add((data as JSString).toDart);
      } else {
        _controller.add(data.dartify().toString());
      }
    }).toJS;

    _socket.onclose = ((web.CloseEvent _) {
      if (!_controller.isClosed) {
        _controller.close();
      }
    }).toJS;

    _socket.onerror = ((web.Event _) {
      if (!_controller.isClosed) {
        _controller.addError(StateError('WebSocket connection error'));
        _controller.close();
      }
    }).toJS;
  }

  @override
  Stream<String> get messages => _controller.stream;

  @override
  void sendText(String text) {
    if (_socket.readyState == web.WebSocket.OPEN) {
      _socket.send(text.toJS);
    }
  }

  @override
  Future<void> close() async {
    _closed = true;
    try {
      _socket.close();
    } catch (_) {}
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }
}

class _WebBackendSyncTransport implements BackendSyncTransport {
  @override
  Future<TransportHttpResponse> sendHttp({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
    required Duration connectionTimeout,
    required Duration requestTimeout,
  }) async {
    final client = http.Client();
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) {
        request.body = body;
      }
      final streamed = await client.send(request).timeout(requestTimeout);
      final response = await http.Response.fromStream(streamed).timeout(requestTimeout);
      return TransportHttpResponse(
        statusCode: response.statusCode,
        body: response.body,
      );
    } finally {
      client.close();
    }
  }

  @override
  Future<SyncWebSocketConnection> connectWebSocket(
    Uri uri, {
    required Duration timeout,
  }) async {
    final socket = web.WebSocket(uri.toString());
    final completer = Completer<SyncWebSocketConnection>();

    late final JSFunction onOpen;
    late final JSFunction onError;

    onOpen = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete(_WebSocketConnection(socket));
      }
    }).toJS;

    onError = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Failed to connect WebSocket to $uri'));
      }
    }).toJS;

    socket.onopen = onOpen;
    socket.onerror = onError;

    try {
      return await completer.future.timeout(timeout);
    } catch (e) {
      try {
        socket.close();
      } catch (_) {}
      rethrow;
    }
  }
}

BackendSyncTransport createPlatformTransport() => _WebBackendSyncTransport();
