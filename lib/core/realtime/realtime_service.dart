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

class RealtimeService {
  RealtimeService({required this.socketUrl, required this.tokenStore});

  final String socketUrl;
  final SessionTokenStore tokenStore;
  io.Socket? _socket;
  final _events = StreamController<String>.broadcast();
  final Map<String, Timer> _debounceTimers = {};

  Stream<String> get events => _events.stream;
  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect() async {
    if (socketUrl.isEmpty || isConnected) return;
    final token = await tokenStore.readAccessToken();
    if (token == null || token.isEmpty) return;
    _socket = io.io(
      socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    )
      ..onConnect((_) {
        _events.add('connected');
      })
      ..onDisconnect((_) {
        _events.add('disconnected');
      })
      ..onConnectError((error) {
        debugPrint('Realtime connection failed: $error');
      });
    _socket!.connect();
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
    for (final timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();
    _socket
      ?..disconnect()
      ..dispose();
    _socket = null;
  }

  void dispose() {
    disconnect();
    _events.close();
  }
}
