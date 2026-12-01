import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/vendor.dart';
import 'api_client.dart';

enum VendorStatusUpdateResult { applied, queued, needsReview }

class VendorOfflineQueueService {
  VendorOfflineQueueService({
    required ApiClient api,
    required this.onChanged,
    FlutterSecureStorage? storage,
    Connectivity? connectivity,
  }) : _api = api,
       _storage = storage ?? _secureStorage,
       _connectivity = connectivity ?? Connectivity() {
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _onConnectivityChanged,
      onError: (Object error) {
        if (kDebugMode) debugPrint('Offline queue connectivity failed: $error');
      },
    );
  }

  static const _secureStorage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    aOptions: AndroidOptions(resetOnError: true, migrateWithBackup: false),
  );
  static const _storagePrefix = 'urban_tanker_vendor_order_queue_';

  final ApiClient _api;
  final VoidCallback onChanged;
  final FlutterSecureStorage _storage;
  final Connectivity _connectivity;
  final Random _random = Random.secure();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  String? _userId;
  List<_QueuedOrderStatus> _entries = [];
  final Set<String> _activeMutations = {};
  final Set<String> _manualRetryIds = {};
  bool _draining = false;
  int revision = 0;

  List<VendorOfflineMutation> get visibleMutations => _entries
      .where((entry) => entry.status != 'discarded')
      .map((entry) => entry.asMutation)
      .toList(growable: false);

  Future<void> bindUser(String? userId) async {
    _userId = userId;
    _entries = [];
    if (userId == null) {
      _notifyChanged();
      return;
    }
    final raw = await _storage.read(key: '$_storagePrefix$userId');
    if (raw != null) {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw const FormatException(
          'The saved vendor update queue is invalid.',
        );
      }
      _entries = decoded
          .whereType<Map<String, dynamic>>()
          .map(_QueuedOrderStatus.fromJson)
          .toList();
    }
    _notifyChanged();
    unawaited(_drainSafely());
  }

  Future<VendorStatusUpdateResult> enqueueStatusTransition({
    required String orderId,
    required String expectedStatus,
    required String status,
    String? fulfilmentId,
  }) async {
    final userId = _userId;
    if (userId == null) throw StateError('Sign in as a vendor first.');
    if (!const {'accepted', 'en_route'}.contains(expectedStatus) ||
        !const {'en_route', 'arrived'}.contains(status)) {
      throw ArgumentError('This status transition cannot be queued.');
    }
    if ((expectedStatus == 'accepted' && status != 'en_route') ||
        (expectedStatus == 'en_route' && status != 'arrived')) {
      throw ArgumentError('This status transition cannot be queued.');
    }

    final entry = _QueuedOrderStatus(
      id: _newId(),
      orderId: orderId,
      entityType: fulfilmentId == null ? 'booking' : 'fulfilment',
      expectedStatus: expectedStatus,
      status: status,
      state: 'queued',
    );
    _entries = [..._entries, entry];
    await _save();
    _notifyChanged();

    if (!await _isConnected()) return VendorStatusUpdateResult.queued;
    await _drain();
    final updated = _find(entry.id);
    if (updated == null) return VendorStatusUpdateResult.applied;
    return updated.status == 'conflict'
        ? VendorStatusUpdateResult.needsReview
        : VendorStatusUpdateResult.queued;
  }

  Future<void> retry(String id) async {
    final entry = _find(id);
    if (entry == null) {
      await _api.retryVendorMutation(id);
      return;
    }
    if (entry.status == 'discarded') {
      throw StateError('This saved update was discarded.');
    }
    if (!await _isConnected()) {
      throw StateError('Connect to the internet before retrying this update.');
    }
    _manualRetryIds.add(id);
    try {
      await _replace(entry.copyWith(state: 'queued', clearError: true));
      await _replay(id, manual: true);
      final updated = _find(id);
      if (updated?.status == 'conflict') {
        throw StateError(updated?.error ?? 'Review the current order status.');
      }
    } finally {
      _manualRetryIds.remove(id);
    }
  }

  Future<void> discard(String id) async {
    final entry = _find(id);
    if (entry == null) {
      await _api.discardVendorMutation(id);
      return;
    }
    await _replace(entry.copyWith(state: 'discarded', clearError: true));
    if (await _isConnected()) unawaited(_drainSafely());
  }

  Future<void> dispose() async {
    await _connectivitySubscription?.cancel();
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    if (results.any((result) => result != ConnectivityResult.none)) {
      unawaited(_drainSafely());
    }
  }

  Future<void> _drainSafely() async {
    try {
      await _drain();
    } catch (error) {
      if (kDebugMode) debugPrint('Offline queue sync failed: $error');
    }
  }

  Future<void> _drain() async {
    if (_draining || _userId == null) return;
    _draining = true;
    try {
      if (!await _isConnected()) return;
      for (final entry in [..._entries]) {
        if (entry.status == 'discarded') {
          await _syncDiscard(entry);
        } else if (entry.status == 'queued' &&
            !_manualRetryIds.contains(entry.id)) {
          await _replay(entry.id);
        }
      }
    } finally {
      _draining = false;
    }
  }

  Future<void> _replay(String id, {bool manual = false}) async {
    final entry = _find(id);
    if (entry == null ||
        entry.status == 'discarded' ||
        !_activeMutations.add(id)) {
      return;
    }
    try {
      final mutation = await _api.queueVendorMutation(
        id: entry.id,
        mutationType: entry.entityType == 'booking'
            ? 'order_transition'
            : 'fulfilment_transition',
        entityType: entry.entityType,
        entityId: entry.orderId,
        payload: entry.payload,
      );
      final registered = entry.copyWith(registered: true);
      await _replace(registered);
      if (mutation.status == 'applied') {
        await _remove(id);
        return;
      }
      if (mutation.status == 'discarded') {
        await _replace(registered.copyWith(state: 'discarded'));
        return;
      }
      final result = manual
          ? await _api.retryVendorMutation(id)
          : await _api.replayVendorMutation(id);
      if (result.status == 'applied') {
        await _remove(id);
      } else if (result.status == 'conflict') {
        await _replace(
          registered.copyWith(
            state: 'conflict',
            error:
                result.lastError ?? 'Order status changed; review this update.',
          ),
        );
      } else if (result.status == 'discarded') {
        await _replace(registered.copyWith(state: 'discarded'));
      } else if (result.status != 'processing') {
        await _replace(
          registered.copyWith(
            state: 'conflict',
            error: result.lastError ?? 'The update needs manual review.',
          ),
        );
      }
    } catch (error) {
      if (_isTransportFailure(error)) {
        if (manual) {
          final current = _find(id);
          if (current != null) {
            await _replace(
              current.copyWith(
                state: 'conflict',
                error:
                    'Could not reach the server. Review and retry when online.',
              ),
            );
          }
        }
        return;
      }
      final current = _find(id);
      if (current == null) rethrow;
      await _replace(
        current.copyWith(
          state: 'conflict',
          error: error is ApiException ? error.message : error.toString(),
        ),
      );
    } finally {
      _activeMutations.remove(id);
    }
  }

  Future<void> _syncDiscard(_QueuedOrderStatus entry) async {
    try {
      if (!entry.registered) {
        await _api.queueVendorMutation(
          id: entry.id,
          mutationType: entry.entityType == 'booking'
              ? 'order_transition'
              : 'fulfilment_transition',
          entityType: entry.entityType,
          entityId: entry.orderId,
          payload: entry.payload,
        );
        await _replace(entry.copyWith(registered: true));
      }
      await _api.discardVendorMutation(entry.id);
      await _remove(entry.id);
    } catch (error) {
      if (_isTransportFailure(error)) return;
      rethrow;
    }
  }

  Future<bool> _isConnected() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((result) => result != ConnectivityResult.none);
  }

  bool _isTransportFailure(Object error) =>
      error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException ||
      (error is ApiException &&
          const {502, 503, 504}.contains(error.statusCode));

  String _newId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  _QueuedOrderStatus? _find(String id) {
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Future<void> _replace(_QueuedOrderStatus updated) async {
    _entries = [
      for (final entry in _entries)
        if (entry.id == updated.id) updated else entry,
    ];
    await _save();
    _notifyChanged();
  }

  Future<void> _remove(String id) async {
    _entries = _entries.where((entry) => entry.id != id).toList();
    await _save();
    _notifyChanged();
  }

  Future<void> _save() async {
    final userId = _userId;
    if (userId == null) return;
    final key = '$_storagePrefix$userId';
    if (_entries.isEmpty) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(
        key: key,
        value: jsonEncode(_entries.map((entry) => entry.toJson()).toList()),
      );
    }
  }

  void _notifyChanged() {
    revision++;
    onChanged();
  }
}

class _QueuedOrderStatus {
  const _QueuedOrderStatus({
    required this.id,
    required this.orderId,
    required this.entityType,
    required this.expectedStatus,
    required this.status,
    required this.state,
    this.error,
    this.registered = false,
  });

  final String id;
  final String orderId;
  final String entityType;
  final String expectedStatus;
  final String status;
  final String state;
  final String? error;
  final bool registered;

  Map<String, dynamic> get payload => {
    'action': 'status',
    'status': status,
    'expectedStatus': expectedStatus,
  };

  VendorOfflineMutation get asMutation => VendorOfflineMutation(
    id: id,
    type: entityType == 'booking'
        ? 'order_transition'
        : 'fulfilment_transition',
    entityType: entityType,
    entityId: orderId,
    status: state,
    payload: payload,
    lastError: error,
  );

  _QueuedOrderStatus copyWith({
    String? state,
    String? error,
    bool? registered,
    bool clearError = false,
  }) => _QueuedOrderStatus(
    id: id,
    orderId: orderId,
    entityType: entityType,
    expectedStatus: expectedStatus,
    status: status,
    state: state ?? this.state,
    error: clearError ? null : error ?? this.error,
    registered: registered ?? this.registered,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'orderId': orderId,
    'entityType': entityType,
    'expectedStatus': expectedStatus,
    'status': status,
    'state': state,
    if (error != null) 'error': error,
    'registered': registered,
  };

  factory _QueuedOrderStatus.fromJson(Map<String, dynamic> json) =>
      _QueuedOrderStatus(
        id: (json['id'] ?? '').toString(),
        orderId: (json['orderId'] ?? '').toString(),
        entityType: (json['entityType'] ?? 'booking').toString(),
        expectedStatus: (json['expectedStatus'] ?? '').toString(),
        status: (json['status'] ?? '').toString(),
        state: (json['state'] ?? 'queued').toString(),
        error: json['error']?.toString(),
        registered: json['registered'] == true,
      );
}
