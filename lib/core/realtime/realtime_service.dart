import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';
import '../storage/session_token_store.dart';

final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final service = RealtimeService(
    socketUrl: ref.watch(appConfigProvider).socketBaseUrl,
    tokenStore: ref.watch(sessionTokenStoreProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

final realtimeConnectionProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(realtimeServiceProvider);
  return service.connectionState;
});

class RealtimeService {
  RealtimeService({required this.socketUrl, required this.tokenStore});

  final String socketUrl;
  final SessionTokenStore tokenStore;
  io.Socket? _socket;
  final _events = StreamController<String>.broadcast();
  final _connectionState = StreamController<bool>.broadcast();
  final Map<String, Timer> _debounceTimers = {};
  Timer? _reconnectTimer;
  bool _shouldReconnect = false;
  int _reconnectAttempts = 0;

  Stream<String> get events => _events.stream;
  Stream<bool> get connectionState => _connectionState.stream;
  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect() async {
    if (socketUrl.isEmpty || isConnected) return;
    _shouldReconnect = true;
    _reconnectTimer?.cancel();
    final token = await tokenStore.readAccessToken();
    if (token == null || token.isEmpty) {
      _scheduleReconnect();
      return;
    }
    _socket
      ?..disconnect()
      ..dispose();
    _socket =
        io.io(
            socketUrl,
            io.OptionBuilder()
                .setTransports(['websocket'])
                .setAuth({'token': token})
                .disableAutoConnect()
                .build(),
          )
          ..onConnect((_) {
            _reconnectAttempts = 0;
            _reconnectTimer?.cancel();
            _connectionState.add(true);
            _events.add('connected');
          })
          ..onDisconnect((_) {
            _connectionState.add(false);
            _events.add('disconnected');
            _scheduleReconnect();
          })
          ..onConnectError((error) {
            debugPrint('Realtime connection failed: $error');
            _scheduleReconnect();
          });
    _socket!.connect();
  }

  void _scheduleReconnect() {
    if (!_shouldReconnect ||
        socketUrl.isEmpty ||
        _reconnectTimer?.isActive == true) {
      return;
    }
    final exponent = _reconnectAttempts > 4 ? 4 : _reconnectAttempts;
    final delay = Duration(seconds: 2 * (1 << exponent));
    _reconnectAttempts++;
    _reconnectTimer = Timer(delay, () {
      unawaited(connect());
    });
  }

  void listen(String event) {
    _socket?.on(event, (_) => _emitDebounced(event));
  }

  void emit(String event, Map<String, dynamic> data) {
    _socket?.emit(event, data);
  }

  void _emitDebounced(String event) {
    _debounceTimers[event]?.cancel();
    _debounceTimers[event] = Timer(const Duration(milliseconds: 500), () {
      _events.add(event);
    });
  }

  void disconnect() {
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    for (final timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();
    _socket
      ?..disconnect()
      ..dispose();
    _socket = null;
    _connectionState.add(false);
  }

  void dispose() {
    disconnect();
    _events.close();
    _connectionState.close();
  }
}
