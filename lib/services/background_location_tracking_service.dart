import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import 'api_client.dart';

class BackgroundLocationTrackingService {
  BackgroundLocationTrackingService({
    required ApiClient api,
    required this.onChanged,
    FlutterSecureStorage? storage,
    this.interval = const Duration(seconds: 30),
  }) : _api = api,
       _storage = storage ?? _secureStorage;

  static const _storageKey = 'urban_tanker_active_location_tracking';
  static const _secureStorage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    aOptions: AndroidOptions(resetOnError: true, migrateWithBackup: false),
  );

  final ApiClient _api;
  final FlutterSecureStorage _storage;
  final VoidCallback onChanged;
  final Duration interval;

  StreamSubscription<Position>? _positionSubscription;
  Timer? _timer;
  Position? _latestPosition;
  bool _sending = false;
  String? _ownerId;
  String? activeBookingId;
  String? activeFulfilmentId;
  String? lastError;
  DateTime? lastSentAt;

  bool isTracking(String bookingId, {String? fulfilmentId}) =>
      activeBookingId == bookingId && activeFulfilmentId == fulfilmentId;

  String get statusMessage {
    final error = lastError;
    if (error != null) return error;
    if (activeBookingId == null) {
      return 'Background location sharing is stopped.';
    }
    final sentAt = lastSentAt;
    if (sentAt == null) return 'Waiting for the first location update.';
    final time = sentAt.toLocal();
    return 'Last shared at ${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> start({
    required String userId,
    required String bookingId,
    String? fulfilmentId,
  }) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Turn on location services to share delivery location.');
    }

    if (Platform.isAndroid) {
      var notifications = await Permission.notification.status;
      if (!notifications.isGranted) {
        notifications = await Permission.notification.request();
      }
      if (!notifications.isGranted) {
        throw StateError(
          'Enable notifications so Android can show the ongoing delivery tracking notice.',
        );
      }
    }

    var whenInUse = await Permission.locationWhenInUse.status;
    if (!whenInUse.isGranted) {
      whenInUse = await Permission.locationWhenInUse.request();
    }
    if (!whenInUse.isGranted) {
      throw StateError(
        'Location permission is required for delivery tracking.',
      );
    }

    var always = await Permission.locationAlways.status;
    if (!always.isGranted) {
      always = await Permission.locationAlways.request();
    }
    if (!always.isGranted) {
      throw StateError(
        'Allow location access all the time to continue tracking in the background.',
      );
    }

    if (isTracking(bookingId, fulfilmentId: fulfilmentId) &&
        _ownerId == userId) {
      return;
    }
    await stop();
    _ownerId = userId;
    activeBookingId = bookingId;
    activeFulfilmentId = fulfilmentId;
    lastError = null;
    lastSentAt = null;
    try {
      await _storage.write(
        key: _storageKey,
        value: jsonEncode({
          'userId': userId,
          'bookingId': bookingId,
          if (fulfilmentId != null) 'fulfilmentId': fulfilmentId,
        }),
      );
      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: _locationSettings,
          ).listen(
            (position) => _latestPosition = position,
            onError: (Object error) => unawaited(_stopAfterError(error)),
            cancelOnError: true,
          );
      _timer = Timer.periodic(
        interval,
        (_) => unawaited(_sendLatestPosition()),
      );
      onChanged();
    } catch (error) {
      await stop();
      rethrow;
    }
  }

  Future<void> restoreForUser(String userId) async {
    final value = await _storage.read(key: _storageKey);
    if (value == null) return;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map<String, dynamic> || decoded['userId'] != userId) {
        await stop(clearStoredState: true);
        return;
      }
      final bookingId = decoded['bookingId'];
      final fulfilmentId = decoded['fulfilmentId'];
      if (bookingId is! String || bookingId.isEmpty) {
        await stop(clearStoredState: true);
        return;
      }
      await start(
        userId: userId,
        bookingId: bookingId,
        fulfilmentId: fulfilmentId is String ? fulfilmentId : null,
      );
    } on FormatException {
      await stop(clearStoredState: true);
    } catch (error) {
      lastError = 'Previous location tracking could not resume: $error';
      await stop(preserveError: true, clearStoredState: true);
    }
  }

  Future<void> stop({
    String? bookingId,
    bool preserveError = false,
    bool clearStoredState = false,
  }) async {
    if (bookingId != null && activeBookingId != bookingId) return;
    final wasTracking =
        activeBookingId != null ||
        _positionSubscription != null ||
        _timer != null;
    if (!wasTracking && !clearStoredState) return;
    _timer?.cancel();
    _timer = null;
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _latestPosition = null;
    _sending = false;
    activeBookingId = null;
    activeFulfilmentId = null;
    _ownerId = null;
    if (!preserveError) {
      lastError = null;
      lastSentAt = null;
    }
    await _storage.delete(key: _storageKey);
    onChanged();
  }

  LocationSettings get _locationSettings {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: interval,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Urban Tanker delivery tracking',
          notificationText: 'Sharing location for your active delivery.',
          notificationChannelName: 'Delivery location',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (Platform.isIOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0,
    );
  }

  Future<void> _sendLatestPosition() async {
    final position = _latestPosition;
    final bookingId = activeBookingId;
    if (position == null || bookingId == null || _sending) return;
    _sending = true;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always) {
        throw StateError('Background location permission was removed.');
      }
      if (activeFulfilmentId != null) {
        await _api.updateMultiServiceFulfilmentLocation(
          fulfilmentId: activeFulfilmentId!,
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } else {
        await _api.updateVendorLocation(
          bookingId: bookingId,
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
        );
      }
      _latestPosition = null;
      lastError = null;
      lastSentAt = DateTime.now();
      onChanged();
    } catch (error) {
      if (error is SocketException ||
          error is TimeoutException ||
          (error is ApiException &&
              (error.statusCode == 429 || error.statusCode >= 500))) {
        lastError =
            'Location upload is delayed; the latest fix will be retried.';
        onChanged();
      } else {
        await _stopAfterError(error);
      }
    } finally {
      _sending = false;
    }
  }

  Future<void> _stopAfterError(Object error) async {
    lastError = 'Location sharing stopped: $error';
    await stop(preserveError: true);
  }
}
