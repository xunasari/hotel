import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/kitchen_order.dart';
import 'backend_sync_transport.dart';

enum SyncEventType {
  roomStatusChanged,
  kitchenOrderCreated,
  kitchenOrderStatusUpdated,
  folioUpdated,
  transportationBooked,
  auditGenerated,
  expenseRecorded,
  expenseDeleted,
  campaignCreated,
  campaignUpdated,
  campaignDeleted,
  floorsUpdated,
  pricingUpdated,
}

class SyncEvent {
  final String id;
  final SyncEventType type;
  final String entityId;
  final Map<String, dynamic> payload;
  final String? method;
  final String? endpoint;
  final Map<String, dynamic>? body;
  final DateTime timestamp;

  const SyncEvent({
    required this.id,
    required this.type,
    required this.entityId,
    required this.payload,
    this.method,
    this.endpoint,
    this.body,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'entityId': entityId,
        'payload': payload,
        'method': method,
        'endpoint': endpoint,
        'body': body,
        'timestamp': timestamp.toIso8601String(),
      };

  factory SyncEvent.fromJson(Map<String, dynamic> json) => SyncEvent(
        id: json['id'] as String,
        type: SyncEventType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => SyncEventType.roomStatusChanged,
        ),
        entityId: json['entityId'] as String,
        payload: (json['payload'] as Map?)?.cast<String, dynamic>() ?? const {},
        method: json['method'] as String?,
        endpoint: json['endpoint'] as String?,
        body: (json['body'] as Map?)?.cast<String, dynamic>(),
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}

class LanWsMessage {
  final String type;
  final String? entityId;
  final String? originTerminalId;
  final DateTime timestamp;
  final dynamic payload;

  const LanWsMessage({
    required this.type,
    this.entityId,
    this.originTerminalId,
    required this.timestamp,
    required this.payload,
  });

  factory LanWsMessage.fromJson(Map<String, dynamic> json) {
    return LanWsMessage(
      type: json['type'] as String? ?? 'unknown',
      entityId: json['entityId'] as String?,
      originTerminalId: json['originTerminalId'] as String?,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      payload: json['payload'],
    );
  }
}

class LanOperationResult {
  final bool sent;
  final bool isConflict;
  final int? statusCode;
  final String? errorMessage;
  final dynamic data;

  const LanOperationResult({
    required this.sent,
    this.isConflict = false,
    this.statusCode,
    this.errorMessage,
    this.data,
  });
}

class BackendSyncService extends ChangeNotifier {
  static const String _syncQueueKey = 'hotel_sync_queue_v1';
  static const String _lastSyncKey = 'hotel_last_sync_v1';
  static const String _serverUrlKey = 'hotel_lan_server_url_v1';
  static const String _terminalIdKey = 'hotel_lan_terminal_id_v1';

  // Optional build-time overrides for hosted Cloud/Demo deployments (e.g. Render):
  //   --dart-define=API_BASE_URL=https://grand-oasis-hotel-demo-api.onrender.com
  //   --dart-define=WS_BASE_URL=wss://grand-oasis-hotel-demo-api.onrender.com/ws
  static const String envApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String envWsBaseUrl = String.fromEnvironment('WS_BASE_URL');
  static const String localDefaultServerUrl = 'http://localhost:3000';

  static bool get hasEnvApiBaseUrl => envApiBaseUrl.trim().isNotEmpty;
  static bool get hasEnvWsBaseUrl => envWsBaseUrl.trim().isNotEmpty;
  static String get defaultServerUrl =>
      hasEnvApiBaseUrl ? normalizeServerUrl(envApiBaseUrl) : localDefaultServerUrl;

  final bool enableAutoReconnect;
  final BackendSyncTransport _transport = createBackendSyncTransport();
  bool _isDisposed = false;

  bool _isOnline = true;
  bool _isConnected = false;
  bool _isWebSocketConnected = false;
  bool _isSyncing = false;
  int _activeWsConnections = 0;
  DateTime? _lastSyncTime;
  String? _lastError;
  String _serverUrl = defaultServerUrl;
  String _terminalId = 'term_local';
  List<SyncEvent> _pendingQueue = [];

  SyncWebSocketConnection? _webSocket;
  StreamSubscription<String>? _wsSubscription;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;

  // Real-time Event Streams
  final StreamController<KitchenOrder> _kitchenOrderStreamController =
      StreamController<KitchenOrder>.broadcast();
  final StreamController<SyncEvent> _syncEventStreamController =
      StreamController<SyncEvent>.broadcast();
  final StreamController<LanWsMessage> _remoteEventController =
      StreamController<LanWsMessage>.broadcast();

  Stream<KitchenOrder> get onKitchenOrder => _kitchenOrderStreamController.stream;
  Stream<SyncEvent> get onSyncEvent => _syncEventStreamController.stream;
  Stream<LanWsMessage> get onRemoteEvent => _remoteEventController.stream;

  bool get isOnline => _isOnline;
  bool get isConnected => _isConnected;
  bool get isWebSocketConnected => _isWebSocketConnected;
  bool get isSyncing => _isSyncing;
  int get activeWsConnections => _activeWsConnections;
  int get pendingQueueCount => _pendingQueue.length;
  DateTime? get lastSyncTime => _lastSyncTime;
  String? get lastError => _lastError;
  String get serverUrl => _serverUrl;
  String get cloudEndpoint => _serverUrl; // Backwards-compatible getter
  String get terminalId => _terminalId;

  BackendSyncService({
    String? initialServerUrl,
    this.enableAutoReconnect = false,
  }) {
    if (initialServerUrl != null && initialServerUrl.trim().isNotEmpty) {
      _serverUrl = normalizeServerUrl(initialServerUrl);
    }
    _loadState();
  }

  static String normalizeServerUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return localDefaultServerUrl;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = trimmed.contains('.onrender.com')
          ? 'https://$trimmed'
          : 'http://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static String normalizeWsUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return 'ws://localhost:3000/ws';
    if (trimmed.startsWith('https://')) {
      trimmed = 'wss://${trimmed.substring(8)}';
    } else if (trimmed.startsWith('http://')) {
      trimmed = 'ws://${trimmed.substring(7)}';
    } else if (!trimmed.startsWith('ws://') && !trimmed.startsWith('wss://')) {
      trimmed = trimmed.contains('.onrender.com')
          ? 'wss://$trimmed'
          : 'ws://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    final parsed = Uri.parse(trimmed);
    if (parsed.path.isEmpty || parsed.path == '/') {
      return parsed.replace(path: '/ws').toString();
    }
    return trimmed;
  }

  Uri get resolvedWebSocketUri {
    if (hasEnvWsBaseUrl && _serverUrl == defaultServerUrl) {
      return Uri.parse(normalizeWsUrl(envWsBaseUrl));
    }
    final uri = Uri.parse(_serverUrl);
    final wsScheme = uri.scheme == 'https' ? 'wss' : 'ws';
    final basePath = uri.path.endsWith('/')
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    return uri.replace(
      scheme: wsScheme,
      path: '$basePath/ws',
    );
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_serverUrlKey);
      if (savedUrl != null && savedUrl.isNotEmpty) {
        _serverUrl = normalizeServerUrl(savedUrl);
      }

      var savedTerminalId = prefs.getString(_terminalIdKey);
      if (savedTerminalId == null || savedTerminalId.isEmpty) {
        final rand = Random().nextInt(9000) + 1000;
        savedTerminalId = 'term_${DateTime.now().millisecondsSinceEpoch}_$rand';
        await prefs.setString(_terminalIdKey, savedTerminalId);
      }
      _terminalId = savedTerminalId;

      final lastSyncStr = prefs.getString(_lastSyncKey);
      if (lastSyncStr != null) {
        _lastSyncTime = DateTime.tryParse(lastSyncStr);
      }

      final rawQueue = prefs.getString(_syncQueueKey);
      if (rawQueue != null && rawQueue.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(rawQueue);
        _pendingQueue = decoded
            .map((item) => SyncEvent.fromJson(item as Map<String, dynamic>))
            .toList();
      }
      if (!_isDisposed) notifyListeners();
    } catch (e) {
      debugPrint('Error loading sync state: $e');
    }
  }

  Future<void> _saveQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_pendingQueue.map((e) => e.toJson()).toList());
      await prefs.setString(_syncQueueKey, encoded);
      if (_lastSyncTime != null) {
        await prefs.setString(_lastSyncKey, _lastSyncTime!.toIso8601String());
      }
    } catch (e) {
      debugPrint('Error saving sync queue: $e');
    }
  }

  /// Initialize live LAN connection (health check + WebSocket + queue replay)
  Future<bool> initializeLanConnection() async {
    if (_isDisposed || !_isOnline) return false;
    final healthy = await checkHealth();
    if (healthy) {
      await connectWebSocket();
      if (_pendingQueue.isNotEmpty) {
        await syncNow();
      }
    }
    if (enableAutoReconnect && !_isDisposed) {
      _startReconnectLoop();
    }
    return healthy;
  }

  void _startReconnectLoop() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (_isDisposed || !_isOnline) return;
      if (!_isConnected || !_isWebSocketConnected) {
        final ok = await checkHealth();
        if (ok && !_isWebSocketConnected) {
          await connectWebSocket();
        }
        if (ok && _pendingQueue.isNotEmpty && !_isSyncing) {
          await syncNow();
        }
      }
    });
  }

  /// Toggle LAN Sync mode (Online vs Local Offline Mode)
  void setNetworkOnline(bool online) {
    if (_isOnline == online) return;
    _isOnline = online;
    if (!online) {
      _isConnected = false;
      _disconnectWebSocket();
    }
    if (!_isDisposed) notifyListeners();
    if (_isOnline) {
      initializeLanConnection();
    }
  }

  /// Update and persist the LAN server URL (e.g., `http://192.168.1.100:3000`)
  Future<bool> updateServerUrl(String url) async {
    final normalized = normalizeServerUrl(url);
    _serverUrl = normalized;
    _lastError = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_serverUrlKey, normalized);
    } catch (e) {
      debugPrint('Failed saving server URL: $e');
    }

    _disconnectWebSocket();
    _isConnected = false;
    if (!_isDisposed) notifyListeners();

    if (_isOnline) {
      return initializeLanConnection();
    }
    return false;
  }

  void updateCloudEndpoint(String endpoint) {
    updateServerUrl(endpoint);
  }

  /// Ping LAN server `/health` endpoint
  Future<bool> checkHealth() async {
    if (!_isOnline || _isDisposed) return false;
    try {
      final res = await _httpRequest(method: 'GET', path: '/health');
      if (res.sent && res.data is Map) {
        final data = res.data as Map;
        _isConnected = data['status'] == 'ok';
        _activeWsConnections = (data['wsConnections'] as num?)?.toInt() ?? 0;
        _lastError = _isConnected ? null : (data['error'] as String?);
      } else {
        _isConnected = false;
        _lastError = res.errorMessage ?? 'Server unreachable';
      }
    } catch (e) {
      _isConnected = false;
      _lastError = e.toString();
    }
    if (!_isDisposed) notifyListeners();
    return _isConnected;
  }

  /// Establish real-time WebSocket connection to resolved `ws://` / `wss://` endpoint
  Future<void> connectWebSocket() async {
    if (_isDisposed || !_isOnline) return;
    if (_isWebSocketConnected && _webSocket != null) return;

    try {
      final wsUri = resolvedWebSocketUri;
      final isSecure = wsUri.scheme == 'wss';

      final socket = await _transport.connectWebSocket(
        wsUri,
        timeout: isSecure ? const Duration(seconds: 10) : const Duration(seconds: 3),
      );
      if (_isDisposed) {
        await socket.close();
        return;
      }

      _webSocket = socket;
      _isWebSocketConnected = true;
      _isConnected = true;
      _lastError = null;
      if (!_isDisposed) notifyListeners();

      _wsSubscription?.cancel();
      _wsSubscription = socket.messages.listen(
        (raw) {
          if (_isDisposed) return;
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) {
              final msg = LanWsMessage.fromJson(decoded);
              if (msg.type == 'connected' && msg.payload is Map) {
                _activeWsConnections =
                    ((msg.payload as Map)['activeConnections'] as num?)?.toInt() ??
                        _activeWsConnections;
                notifyListeners();
                return;
              }
              if (msg.type == 'pong') return;

              // Ignore messages originated by this exact terminal to prevent double-applying
              if (msg.originTerminalId != null && msg.originTerminalId == _terminalId) {
                return;
              }

              if (!_remoteEventController.isClosed) {
                _remoteEventController.add(msg);
              }
            }
          } catch (e) {
            debugPrint('Error parsing WS message: $e');
          }
        },
        onDone: () {
          _isWebSocketConnected = false;
          _webSocket = null;
          if (!_isDisposed) notifyListeners();
        },
        onError: (_) {
          _isWebSocketConnected = false;
          _webSocket = null;
          if (!_isDisposed) notifyListeners();
        },
        cancelOnError: true,
      );

      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        if (_isWebSocketConnected && _webSocket != null && !_isDisposed) {
          try {
            _webSocket!.sendText('ping');
          } catch (_) {
            _disconnectWebSocket();
          }
        }
      });
    } catch (e) {
      _isWebSocketConnected = false;
      _lastError = e.toString();
      if (!_isDisposed) notifyListeners();
    }
  }

  void _disconnectWebSocket() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _wsSubscription?.cancel();
    _wsSubscription = null;
    try {
      _webSocket?.close();
    } catch (_) {}
    _webSocket = null;
    _isWebSocketConnected = false;
  }

  /// Broadcast live kitchen order to local listeners
  void broadcastKitchenOrder(KitchenOrder order) {
    if (!_kitchenOrderStreamController.isClosed) {
      _kitchenOrderStreamController.add(order);
    }
  }

  /// Enqueue a sync event (used directly or as fallback when HTTP operation cannot reach LAN server)
  Future<void> enqueueEvent({
    required SyncEventType type,
    required String entityId,
    required Map<String, dynamic> payload,
    String? method,
    String? endpoint,
    Map<String, dynamic>? body,
  }) async {
    final event = SyncEvent(
      id: 'sync_${DateTime.now().microsecondsSinceEpoch}',
      type: type,
      entityId: entityId,
      payload: payload,
      method: method,
      endpoint: endpoint,
      body: body,
      timestamp: DateTime.now(),
    );

    _pendingQueue.add(event);
    if (!_syncEventStreamController.isClosed) {
      _syncEventStreamController.add(event);
    }
    await _saveQueue();
    if (!_isDisposed) notifyListeners();
  }

  /// Sends an atomic REST operation to the LAN server immediately when connected,
  /// or queues it in SharedPreferences for replay upon reconnection.
  Future<LanOperationResult> sendOperation({
    required String method,
    required String path,
    Map<String, dynamic>? body,
    required SyncEventType type,
    required String entityId,
    Map<String, dynamic>? payload,
  }) async {
    if (_isOnline && _isConnected) {
      final res = await _httpRequest(method: method, path: path, body: body);
      if (res.sent) {
        _lastSyncTime = DateTime.now();
        _lastError = null;
        await _saveQueue();
        if (_pendingQueue.isNotEmpty && !_isSyncing) {
          unawaited(syncNow());
        }
        if (!_isDisposed) notifyListeners();
        return res;
      }

      // Server rejected due to concurrency conflict (e.g. room double-booked by another desktop)
      if (res.isConflict) {
        _lastError = res.errorMessage;
        if (!_isDisposed) notifyListeners();
        return res;
      }
    }

    // Offline or unreachable: persist operation cleanly in SharedPreferences queue
    await enqueueEvent(
      type: type,
      entityId: entityId,
      payload: payload ?? body ?? const {},
      method: method,
      endpoint: path,
      body: body,
    );
    return const LanOperationResult(sent: false, errorMessage: 'Queued offline');
  }

  /// Fetch full PostgreSQL snapshot to hydrate terminal on connect or after conflict
  Future<Map<String, dynamic>?> fetchBootstrapSnapshot() async {
    if (!_isOnline) return null;
    final res = await _httpRequest(method: 'GET', path: '/api/bootstrap');
    if (res.sent && res.data is Map<String, dynamic>) {
      _isConnected = true;
      _lastSyncTime = DateTime.now();
      _lastError = null;
      await _saveQueue();
      if (!_isDisposed) notifyListeners();
      return res.data as Map<String, dynamic>;
    }
    return null;
  }

  /// Seed empty PostgreSQL database from Master terminal snapshot
  Future<bool> pushSeedSnapshot(Map<String, dynamic> snapshot, {bool force = false}) async {
    if (!_isOnline) return false;
    final payload = Map<String, dynamic>.from(snapshot)..['force'] = force;
    final res = await _httpRequest(
      method: 'POST',
      path: '/api/sync/bootstrap',
      body: payload,
    );
    return res.sent;
  }

  /// Flush offline SharedPreferences queue to LAN PostgreSQL server
  Future<void> syncNow() async {
    if (!_isOnline || _isSyncing || _isDisposed) return;

    _isSyncing = true;
    if (!_isDisposed) notifyListeners();

    try {
      final healthy = await checkHealth();
      if (!healthy) {
        return;
      }

      await connectWebSocket();

      // Replay queued REST operations in FIFO order
      final remaining = <SyncEvent>[];
      bool networkDropped = false;

      for (int i = 0; i < _pendingQueue.length; i++) {
        final ev = _pendingQueue[i];
        if (networkDropped) {
          remaining.add(ev);
          continue;
        }

        if (ev.endpoint != null && ev.method != null) {
          final res = await _httpRequest(
            method: ev.method!,
            path: ev.endpoint!,
            body: ev.body,
          );
          if (res.sent || res.isConflict) {
            if (res.isConflict) {
              _lastError = res.errorMessage;
            }
            continue;
          } else {
            networkDropped = true;
            _isConnected = false;
            remaining.add(ev);
          }
        } else {
          final res = await _httpRequest(
            method: 'POST',
            path: '/api/sync/events',
            body: {
              'events': [ev.toJson()],
            },
          );
          if (!res.sent) {
            networkDropped = true;
            _isConnected = false;
            remaining.add(ev);
          }
        }
      }

      _pendingQueue = remaining;
      if (_pendingQueue.isEmpty && !networkDropped) {
        _lastSyncTime = DateTime.now();
        _lastError = null;
      }
      await _saveQueue();
    } catch (e) {
      _lastError = e.toString();
      debugPrint('Sync failed: $e');
    } finally {
      _isSyncing = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<LanOperationResult> _httpRequest({
    required String method,
    required String path,
    Map<String, dynamic>? body,
  }) async {
    try {
      final base = Uri.parse(_serverUrl);
      final basePath = base.path.endsWith('/')
          ? base.path.substring(0, base.path.length - 1)
          : base.path;
      final normalizedPath = path.startsWith('/') ? path : '/$path';
      final targetUri = base.replace(path: '$basePath$normalizedPath');
      final isHttps = targetUri.scheme == 'https';

      final response = await _transport.sendHttp(
        method: method,
        uri: targetUri,
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'x-terminal-id': _terminalId,
        },
        body: body != null ? jsonEncode(body) : null,
        connectionTimeout:
            isHttps ? const Duration(seconds: 12) : const Duration(seconds: 2),
        requestTimeout:
            isHttps ? const Duration(seconds: 18) : const Duration(seconds: 4),
      );

      dynamic decoded;
      if (response.body.isNotEmpty) {
        try {
          decoded = jsonDecode(response.body);
        } catch (_) {
          decoded = response.body;
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return LanOperationResult(
          sent: true,
          statusCode: response.statusCode,
          data: decoded,
        );
      }

      final msg = decoded is Map && decoded['error'] != null
          ? decoded['error'].toString()
          : 'HTTP ${response.statusCode}';

      if (response.statusCode == 409) {
        return LanOperationResult(
          sent: false,
          isConflict: true,
          statusCode: 409,
          errorMessage: msg,
          data: decoded,
        );
      }

      return LanOperationResult(
        sent: false,
        statusCode: response.statusCode,
        errorMessage: msg,
        data: decoded,
      );
    } catch (e) {
      return LanOperationResult(
        sent: false,
        errorMessage: e.toString(),
      );
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _reconnectTimer?.cancel();
    _disconnectWebSocket();
    _kitchenOrderStreamController.close();
    _syncEventStreamController.close();
    _remoteEventController.close();
    super.dispose();
  }
}
